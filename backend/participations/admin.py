from django.contrib import admin
from .models import Registration


@admin.register(Registration)
class RegistrationAdmin(admin.ModelAdmin):
    list_display = ("event", "user", "status", "attendance",
                    "validated_hours", "created_at")
    list_filter = ("status", "attendance")
    search_fields = ("event__title", "user__email")
