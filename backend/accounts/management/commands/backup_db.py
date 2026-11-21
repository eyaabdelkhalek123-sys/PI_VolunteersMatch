"""Sauvegarde de la base SQLite : `python manage.py backup_db`

Crée backups/db_AAAAMMJJ_HHMMSS.sqlite3 (copie cohérente, même si le
serveur tourne) et ne garde que les 10 dernières sauvegardes.
"""
import sqlite3
from datetime import datetime

from django.conf import settings
from django.core.management.base import BaseCommand, CommandError

KEEP = 10


class Command(BaseCommand):
    help = "Sauvegarde la base de données SQLite dans le dossier backups/."

    def handle(self, *args, **options):
        db = settings.DATABASES["default"]
        if "sqlite3" not in db["ENGINE"]:
            raise CommandError("Cette commande ne gère que SQLite.")
        folder = settings.BASE_DIR / "backups"
        folder.mkdir(exist_ok=True)
        target = folder / f"db_{datetime.now():%Y%m%d_%H%M%S}.sqlite3"

        src = sqlite3.connect(str(db["NAME"]))
        dst = sqlite3.connect(str(target))
        with dst:
            src.backup(dst)
        src.close()
        dst.close()

        old = sorted(folder.glob("db_*.sqlite3"))[:-KEEP]
        for f in old:
            f.unlink()
        self.stdout.write(self.style.SUCCESS(f"Sauvegarde créée : {target}"))
