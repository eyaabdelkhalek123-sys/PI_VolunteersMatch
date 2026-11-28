"""Liens de téléchargement signés et à durée limitée.

Les fichiers (attestations PDF, exports) sont protégés par le JWT, mais un
navigateur ne peut pas envoyer l'en-tête Authorization. L'application
demande donc d'abord un lien signé (valable quelques minutes), puis l'ouvre.
"""
from django.conf import settings
from django.core import signing

SALT = "volunteersmatch-download" #fait la distiguation entre les liens normales et celles de telechargements


def make_token(payload: dict) -> str: #genere un TOKEN temp pour les attestations 
    return signing.dumps(payload, salt=SALT, compress=True)


def read_token(token: str): #verif TOKEN recu
    """Renvoie le contenu du jeton, ou None s'il est invalide / expiré."""
    try:
        return signing.loads(
            token, salt=SALT,
            max_age=getattr(settings, "DOWNLOAD_LINK_MAX_AGE", 600))
    except signing.BadSignature:  # inclut SignatureExpired
        return None


def download_url(request, payload: dict) -> str: #construit URL de deownload
    return request.build_absolute_uri(
        f"/api/downloads/{make_token(payload)}/")
