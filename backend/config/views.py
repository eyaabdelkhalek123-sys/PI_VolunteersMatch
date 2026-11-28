from django.db import connection
from django.http import JsonResponse


def health(request):
    """Route /health : repond 200 si l'application ET la base fonctionnent."""
    try:
        with connection.cursor() as cursor:
            cursor.execute("SELECT 1")
    except Exception:
        return JsonResponse({"status": "error", "database": "down"}, status=503)
    return JsonResponse({"status": "ok", "database": "up"})