"""Fixture locale du contrat ORO avec un compte et des données fictives."""
import argparse
from datetime import datetime, timezone
from email import policy
from email.parser import BytesParser
from http.server import BaseHTTPRequestHandler, HTTPServer
import json
from urllib.parse import parse_qs, urlsplit
from uuid import uuid4

COMPTE = {
    "id": "usr_demo",
    "nom": "Citoyen ORO",
    "email": "demo@oro.test",
    "green_tokens": 1,
}
SIGNALEMENTS = [{
    "id": "sig_demo",
    "utilisateur_id": COMPTE["id"],
    "statut": "TRAITE",
    "green_token_attribue": True,
    "date_creation": datetime.now(timezone.utc).isoformat(),
}]
ROUTE = "/api/v1/signalements"


class Demo(BaseHTTPRequestHandler):
    def repondre(self, statut, contenu):
        corps = json.dumps(contenu, ensure_ascii=False).encode("utf-8")
        self.send_response(statut)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(corps)))
        self.end_headers()
        self.wfile.write(corps)

    def do_GET(self):
        uri = urlsplit(self.path)
        if uri.path != ROUTE:
            return self.repondre(404, {"message": "Route inconnue"})
        if parse_qs(uri.query).get("utilisateur_id") != [COMPTE["id"]]:
            return self.repondre(403, {"message": "Compte de démonstration inconnu"})
        self.repondre(200, SIGNALEMENTS)

    def do_POST(self):
        try:
            taille = int(self.headers.get("Content-Length", "0"))
            if not 0 < taille <= 8 * 1024 * 1024:
                return self.repondre(413, {"message": "Taille invalide"})
            corps = self.rfile.read(taille)
            if self.path == "/api/v1/auth/login":
                champs = json.loads(corps)
                if champs == {"email": COMPTE["email"], "password": "oro-demo"}:
                    return self.repondre(200, COMPTE)
                return self.repondre(401, {"message": "Identifiants incorrects"})
            if self.path != ROUTE:
                return self.repondre(404, {"message": "Route inconnue"})
            type_contenu = self.headers.get("Content-Type", "")
            message = BytesParser(policy=policy.default).parsebytes(
                f"Content-Type: {type_contenu}\r\n\r\n".encode() + corps
            )
            champs = {
                part.get_param("name", header="content-disposition"): part
                for part in message.iter_parts()
            }
            def lire(nom):
                return champs[nom].get_content().strip()
            photo = champs["photo"]
            ia_est_valide = lire("ia_est_valide")
            ia_classe = lire("ia_classe")
            ia_confiance = float(lire("ia_confiance"))
            ia_modele_version = lire("ia_modele_version") if "ia_modele_version" in champs else None
            if (
                photo.get_content_type() != "image/jpeg"
                or not photo.get_payload(decode=True).startswith(b"\xff\xd8\xff")
                or lire("utilisateur_id") != COMPTE["id"]
                or ia_est_valide not in ("true", "false")
                or not ia_classe
                or not 0 <= ia_confiance <= 1
                or (ia_est_valide == "true" and ia_confiance < 0.65)
                or not -90 <= float(lire("latitude")) <= 90
                or not -180 <= float(lire("longitude")) <= 180
            ):
                raise ValueError("Signalement invalide")
            signalement = {
                "id": uuid4().hex,
                "utilisateur_id": COMPTE["id"],
                "statut": "EN_TRAITEMENT",
                "green_token_attribue": False,
                "image": None,
                "ia_est_valide": ia_est_valide == "true",
                "ia_classe": ia_classe,
                "ia_confiance": ia_confiance,
                "ia_modele_version": ia_modele_version,
                "date_creation": datetime.now(timezone.utc).isoformat(),
            }
            SIGNALEMENTS.append(signalement)
            self.repondre(201, signalement)
        except (KeyError, TypeError, ValueError, UnicodeError):
            self.repondre(422, {"message": "Charge utile invalide"})


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8080)
    args = parser.parse_args()
    with HTTPServer((args.host, args.port), Demo) as serveur:
        print(f"API de démonstration sur {args.host}:{args.port}", flush=True)
        serveur.serve_forever()
