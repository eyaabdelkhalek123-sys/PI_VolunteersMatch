# Fiche DevOps : VolunteerMatch

Étudiante : <ABDELKHALEK Eya> | DSI33

## 1. Architecture

```
Développeur --> Pull Request --> GitHub Actions (CI) --> merge sur main
                                                              |
                                            tag vX.Y.Z --> Release
                                                              |
                                   build UNE fois --> GHCR (ghcr.io/.../volunteermatch)
                                                              |
                                          docker pull (sans build) --> test + /health

Exécution : Flutter Web --> Django (gunicorn, non root) --> PostgreSQL (volume)
```

- Application : Django REST, JWT. La base est PostgreSQL en Docker et SQLite en local.
- Conteneurs : `web` (Dockerfile, utilisateur `appuser`, HEALTHCHECK) et `db` (postgres:16-alpine, volume `pgdata`, port non publié, `web` démarre quand `db` est healthy).
- CI : tests Python 3.11 et 3.12, rapport en artifact, build après tests (`needs`).
- Registre : GHCR. Une image publiée n'est jamais reconstruite.

## 2. Version mise en service

- Version : **v1.0.1**
- Image : `ghcr.io/eyaabdelkhalek123-sys/volunteermatch:v1.0.1`
- Environnement de test : `docker-compose.deploy.yml` (aucun `build:`), contrôle de santé sur `/health`.
- Run de la release : <https://github.com/eyaabdelkhalek123-sys/PI_VolunteersMatch/actions/runs/46491457871>

## 3. Déroulé du retour arrière

1. Constat : la version v1.0.1 est jugée défaillante.
2. Les images v1.0.0 et v1.0.1 sont toutes deux conservées dans GHCR.
3. Commande : `APP_IMAGE=...:v1.0.0` puis `docker compose -f docker-compose.deploy.yml up -d`.
4. Compose recrée seulement le conteneur `web`. La base et son volume ne bougent pas.
5. Vérification : `curl http://localhost:8000/health` renvoie `ok`, et `docker inspect` affiche l'image `v1.0.0`.
6. Durée : environ une minute, sans reconstruction.

## 4. Preuves

- Pipeline réussie : <https://github.com/eyaabdelkhalek123-sys/PI_VolunteersMatch/pull/3>
- Pipeline en échec : <https://github.com/eyaabdelkhalek123-sys/PI_VolunteersMatch/pull/6>, première erreur utile : `AssertionError: 200 != 500`
- `main` protégée : une PR rouge ne peut pas être fusionnée.