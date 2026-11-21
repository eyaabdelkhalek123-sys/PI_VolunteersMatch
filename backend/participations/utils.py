from django.db.models import Sum


def total_hours(user):
    """Heures de bénévolat validées : seules les présences comptent."""
    from .models import Registration
    agg = Registration.objects.filter(
        user=user, status=Registration.Status.CONFIRMED,
        attendance=Registration.Attendance.PRESENT,
    ).aggregate(t=Sum("validated_hours"))
    return float(agg["t"] or 0)
