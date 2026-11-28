from django.contrib.auth.password_validation import validate_password
from rest_framework import serializers
from rest_framework.exceptions import AuthenticationFailed, PermissionDenied
from rest_framework_simplejwt.serializers import TokenObtainPairSerializer
from .models import User

class RegisterSerializer(serializers.ModelSerializer): #inscrit et validation 
    password = serializers.CharField(write_only=True)

    class Meta:
        model = User
        fields = [
            "email", "password", "first_name", "last_name", "role",
            "phone", "city", "birth_date", "skills",
            "organization_name", "address", "registration_number", "domains",
        ]

    def validate_role(self, value):
        if value == User.Role.ADMIN:
            raise serializers.ValidationError("Rôle non autorisé.")
        return value

    def validate_password(self, value):
        validate_password(value)
        return value

    def validate(self, attrs):
        if not attrs.get("city"):
            raise serializers.ValidationError({"city": "La ville est obligatoire."})
        if attrs.get("role") == User.Role.ASSOCIATION:
            if not attrs.get("organization_name"):
                raise serializers.ValidationError(
                    {"organization_name": "Le nom de l'association est obligatoire."})
            if not attrs.get("phone"):
                raise serializers.ValidationError(
                    {"phone": "Le téléphone est obligatoire pour une association."})
        return attrs

    def create(self, validated_data):
        return User.objects.create_user(**validated_data)


class UserSerializer(serializers.ModelSerializer): # affiche infos de user 
    class Meta:
        model = User
        fields = [
            "id", "email", "first_name", "last_name", "role", "phone", "city",
            "photo", "description", "website", "is_approved",
            "birth_date", "skills", "organization_name", "address",
            "registration_number", "domains", "rejection_reason",
            "rating_avg", "rating_count", "total_hours",
        ]
        read_only_fields = ["id", "email", "role", "is_approved",
                            "rejection_reason"]

    rating_avg = serializers.SerializerMethodField()
    rating_count = serializers.SerializerMethodField()
    total_hours = serializers.SerializerMethodField()

    def get_rating_avg(self, obj):
        from reviews.utils import rating_summary
        return rating_summary(obj)["avg"]

    def get_rating_count(self, obj):
        from reviews.utils import rating_summary
        return rating_summary(obj)["count"]

    def get_total_hours(self, obj):
        # Heures de bénévolat validées (présences confirmées) : bénévoles
        if obj.role != User.Role.PARTICIPANT:
            return 0
        from participations.utils import total_hours
        return total_hours(obj)


class CustomTokenSerializer(TokenObtainPairSerializer): # gere et genere les TOKEN
    """Renvoie aussi l'utilisateur (rôle) pour la redirection côté Flutter.

    Un compte bloqué par l'administrateur reçoit un message clair (403)
    au lieu du message générique « identifiants incorrects ».
    """
    def validate(self, attrs):
        try:
            data = super().validate(attrs)
        except AuthenticationFailed:
            email = (attrs.get("email") or "").strip()
            u = User.objects.filter(email__iexact=email).first()
            if (u and not u.is_active
                    and u.check_password(attrs.get("password", ""))):
                raise PermissionDenied(
                    "Ce compte a été bloqué par l'administrateur.")
            raise
        data["user"] = UserSerializer(self.user, context=self.context).data
        return data

from .models import ContactMessage


class PublicAssociationSerializer(serializers.ModelSerializer): #affichage publics des associations
    name = serializers.CharField(source="public_name", read_only=True)
    rating_avg = serializers.SerializerMethodField()
    rating_count = serializers.SerializerMethodField()

    class Meta:
        model = User
        # Pas d'e-mail ni de téléphone : données personnelles
        fields = ["id", "name", "city", "description", "website", "domains",
                  "photo", "rating_avg", "rating_count"]

    def get_rating_avg(self, obj):
        from reviews.utils import rating_summary
        return rating_summary(obj)["avg"]

    def get_rating_count(self, obj):
        from reviews.utils import rating_summary
        return rating_summary(obj)["count"]


class ContactSerializer(serializers.ModelSerializer): #validation message contacts
    class Meta:
        model = ContactMessage
        fields = ["first_name", "last_name", "email", "message"]

    def validate_message(self, value):
        if len(value.strip()) < 10:
            raise serializers.ValidationError("Message trop court (10 caractères minimum).")
        return value

