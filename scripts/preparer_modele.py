"""Télécharge les ressources LiteRT épinglées, sans dépendances Python."""
import hashlib
import io
from pathlib import Path
import urllib.request
import zipfile

URL = (
    "https://storage.googleapis.com/mediapipe-models/image_classifier/"
    "efficientnet_lite0/int8/1/efficientnet_lite0.tflite"
)
SHA256 = "bc2ffe19c1118de0c0c2a9088992da5589722656e0fba81421385300a4a34b16"
ASSETS = Path(__file__).resolve().parents[1] / "assets"


def main():
    model = ASSETS / "model.tflite"
    if model.exists() and hashlib.sha256(model.read_bytes()).hexdigest() == SHA256:
        contenu = model.read_bytes()
    else:
        with urllib.request.urlopen(URL, timeout=90) as reponse:
            contenu = reponse.read(8 * 1024 * 1024)
    if hashlib.sha256(contenu).hexdigest() != SHA256:
        raise SystemExit("L’empreinte du modèle ne correspond pas à la version attendue.")
    with zipfile.ZipFile(io.BytesIO(contenu)) as archive:
        labels = archive.read("labels_without_background.txt")
    ASSETS.mkdir(exist_ok=True)
    model.write_bytes(contenu)
    (ASSETS / "labels.txt").write_bytes(labels)
    print("Modèle et labels ORO prêts.")


if __name__ == "__main__":
    main()
