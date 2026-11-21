from django.db.models import Avg, Count


def rating_summary(user):
    """Note moyenne (1 décimale) et nombre d'avis reçus."""
    from .models import Review
    agg = Review.objects.filter(target=user).aggregate(
        avg=Avg("rating"), n=Count("id"))
    avg = round(float(agg["avg"]), 1) if agg["avg"] is not None else None
    return {"avg": avg, "count": agg["n"]}
