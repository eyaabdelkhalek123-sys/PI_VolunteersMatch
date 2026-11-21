from django.contrib import admin
from .models import Review


@admin.register(Review)
class ReviewAdmin(admin.ModelAdmin):
    list_display = ("event", "author", "target", "rating", "reported",
                    "created_at")
    list_filter = ("reported", "rating")
    search_fields = ("author__email", "target__email", "comment")
