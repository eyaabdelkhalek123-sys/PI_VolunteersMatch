# VolunteerMatch

Application de gestion du bénévolat qui met en relation bénévoles et associations.
Backend Django REST + PostgreSQL, frontend Flutter Web.
Projet de fin de module DevOps

## Architecture

Flutter Web  -->  Django REST API (gunicorn)  -->  PostgreSQL
                  conteneur "web"                  conteneur "db"
                       |                                |
                  volume mediadata                 volume pgdata

La chaîne DevOps porte sur le backend et la base de données.

## Démarrer le projet en une commande

Prérequis : Docker Desktop lancé.

```bash
cp .env.example .env && docker compose up --build -d
```

Sous PowerShell :

```powershell
Copy-Item .env.example .env; docker compose up --build -d
```

Vérifier :

```bash
curl http://localhost:8000/health
```

Réponse attendue : `{"status": "ok", "database": "up"}`

Arrêter (les données sont conservées) : `docker compose down`

Pour un vrai usage, remplace `SECRET_KEY` et `DB_PASSWORD` dans `.env`. Ce fichier n'est jamais versionné.

## Développement local sans Docker

```bash
cd backend
python -m venv .venv
.venv\Scripts\activate        # Windows
pip install -r requirements.txt
python manage.py test
python manage.py runserver
```

Sans variable `DB_HOST`, l'application utilise SQLite.

## Script de contrôle

```bash
bash scripts/check.sh
```

Codes de sortie : `0` tout est OK, `1` configuration Django, `2` tests, `3` santé (si `HEALTH_URL` est défini).

## Pipeline CI/CD

| Workflow | Déclencheur | Rôle |
|---|---|---|
| `ci.yml` | Pull Request vers `main` | Tests sur Python 3.11 et 3.12, rapport en artifact, puis build de l'image (`needs: test`) |
| `release.yml` | Tag `vX.Y.Z` | Construit l'image une seule fois, la publie dans GHCR, puis la déploie en test avec contrôle de santé |

Image publiée : `ghcr.io/eyaabdelkhalek123-sys/volunteermatch:vX.Y.Z`

## Déploiement et retour arrière

Le fichier `docker-compose.deploy.yml` n'a aucun `build:` : il ne fait que tirer l'image publiée.

```powershell
$env:APP_IMAGE="ghcr.io/eyaabdelkhalek123-sys/volunteermatch:v1.0.1"
$env:SECRET_KEY="cle-de-demo"; $env:DB_NAME="volunteermatch"
$env:DB_USER="volunteermatch"; $env:DB_PASSWORD="demo-password"
docker compose -f docker-compose.deploy.yml up -d
```

Retour arrière : relancer la même commande avec `APP_IMAGE=...:v1.0.0`.

## Pipelines (livrables)

- Pipeline réussie : <[ADRESSE DE LA PR VERTE](https://github.com/eyaabdelkhalek123-sys/PI_VolunteersMatch/pull/3)>
- Pipeline en échec : <[ADRESSE DE LA PR ROUGE](https://github.com/eyaabdelkhalek123-sys/PI_VolunteersMatch/pull/6)>
- Release réussie : <[ADRESSE DU RUN RELEASE v1.0.0](https://github.com/eyaabdelkhalek123-sys/PI_VolunteersMatch/actions/runs/46490097009)>

## Sécurité

- Aucun secret dans le dépôt : tout passe par les variables d'environnement.
- Le conteneur tourne avec un utilisateur non root.
- Le port PostgreSQL n'est pas publié.

<!-- Release v1.0.1: updated project documentation for the latest release. -->
<!-- ajout de commentaire pour testter la deuxieme version. -->