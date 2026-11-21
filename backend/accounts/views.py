from django.contrib.auth.password_validation import validate_password
from django.contrib.auth.tokens import default_token_generator
from django.core.mail import send_mail
from django.core.exceptions import ValidationError
from django.utils.encoding import force_bytes, force_str
from django.utils.http import urlsafe_base64_decode, urlsafe_base64_encode
from django.shortcuts import get_object_or_404
from rest_framework import generics, permissions, status
from rest_framework.exceptions import NotAuthenticated
from rest_framework.parsers import FormParser, JSONParser, MultiPartParser
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework_simplejwt.views import TokenObtainPairView
from .models import User
from .serializers import (CustomTokenSerializer, RegisterSerializer,
                          UserSerializer, ContactSerializer,
                          PublicAssociationSerializer)

class RegisterView(generics.CreateAPIView):
    serializer_class = RegisterSerializer
    permission_classes = [permissions.AllowAny]


class LoginView(TokenObtainPairView):
    serializer_class = CustomTokenSerializer


class MeView(generics.RetrieveUpdateAPIView):
    serializer_class = UserSerializer
    permission_classes = [permissions.IsAuthenticated]
    parser_classes = [JSONParser, MultiPartParser, FormParser]  # photo/logo

    def get_object(self):
        return self.request.user

    def perform_update(self, serializer):
        user = serializer.save()
        # « Supprimer ma photo » : le client envoie remove_photo=true
        flag = str(self.request.data.get("remove_photo", "")).lower()
        if flag in ("1", "true") and user.photo:
            user.photo.delete(save=False)
            user.photo = None
            user.save(update_fields=["photo"])


class ChangePasswordView(APIView):
    """POST /api/users/me/password/ {old_password, new_password}."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        user = request.user
        old = request.data.get("old_password", "")
        new = request.data.get("new_password", "")
        if not user.check_password(old):
            return Response(
                {"detail": "Mot de passe actuel incorrect."}, status=400)
        try:
            validate_password(new, user)
        except ValidationError as e:
            return Response({"detail": " ".join(e.messages)}, status=400)
        user.set_password(new)
        user.save()
        return Response({"detail": "Mot de passe modifié."})


class PublicProfileView(APIView):
    """GET /api/profiles/<id>/ : profil public (bénévole ou association).

    Pas d'e-mail ni de téléphone. Avec la note moyenne et les avis reçus.
    Le profil d'un bénévole n'est visible que par les utilisateurs connectés
    concernés (lui-même, une association ou l'administrateur).
    """
    permission_classes = [permissions.AllowAny]

    def get(self, request, pk):
        from participations.utils import total_hours
        from reviews.models import Review
        from reviews.serializers import ReviewSerializer
        from reviews.utils import rating_summary

        user = get_object_or_404(
            User, pk=pk, is_active=True,
            role__in=[User.Role.PARTICIPANT, User.Role.ASSOCIATION])
        if user.role == User.Role.ASSOCIATION and not user.is_approved:
            return Response({"detail": "Profil introuvable."}, status=404)
        if user.role == User.Role.PARTICIPANT:
            me = request.user
            if not (me and me.is_authenticated):
                raise NotAuthenticated()
            if me.id != user.id and me.role not in ("association", "admin"):
                return Response({"detail": "Accès refusé."}, status=403)

        photo = request.build_absolute_uri(user.photo.url) if user.photo else None
        reviews = (Review.objects.filter(target=user)
                   .select_related("author", "event", "target")
                   .order_by("-created_at"))
        summary = rating_summary(user)
        data = {
            "id": user.id,
            "role": user.role,
            "name": user.public_name,
            "city": user.city,
            "photo": photo,
            "rating_avg": summary["avg"],
            "rating_count": summary["count"],
            "reviews": ReviewSerializer(
                reviews, many=True, context={"request": request}).data,
        }
        if user.role == User.Role.ASSOCIATION:
            data.update({"description": user.description,
                         "website": user.website, "domains": user.domains})
        else:
            data.update({"skills": user.skills,
                         "total_hours": total_hours(user)})
        return Response(data)


class ForgotPasswordView(APIView):
    permission_classes = [permissions.AllowAny]

    def post(self, request):
        email = request.data.get("email", "")
        user = User.objects.filter(email=email, is_active=True).first()
        if user:
            uid = urlsafe_base64_encode(force_bytes(user.pk))
            token = default_token_generator.make_token(user)
            send_mail(
                "Réinitialisation de votre mot de passe",
                "Pour choisir un nouveau mot de passe, saisissez ces deux "
                "codes dans l'application (écran « Mot de passe oublié ») :"
                f"\n\nuid : {uid}\ntoken : {token}\n\n"
                "Si vous n'êtes pas à l'origine de cette demande, ignorez "
                "ce message.",
                None, [email], fail_silently=True,
            )
        # Même réponse dans tous les cas (on ne révèle pas si l'e-mail existe)
        return Response({"detail": "Si ce compte existe, un e-mail a été envoyé."})


class ResetPasswordView(APIView):
    permission_classes = [permissions.AllowAny]

    def post(self, request):
        try:
            pk = force_str(urlsafe_base64_decode(request.data.get("uid", "")))
            user = User.objects.get(pk=pk)
        except Exception:
            return Response({"detail": "Lien invalide."}, status=400)

        if not default_token_generator.check_token(user, request.data.get("token", "")):
            return Response({"detail": "Lien invalide ou expiré."}, status=400)

        try:
            validate_password(request.data.get("new_password", ""), user)
        except ValidationError as e:
            return Response({"new_password": e.messages}, status=400)

        user.set_password(request.data["new_password"])
        user.save()
        return Response({"detail": "Mot de passe modifié."})

class AssociationListView(generics.ListAPIView):
    serializer_class = PublicAssociationSerializer
    permission_classes = [permissions.AllowAny]
    queryset = User.objects.filter(role="association", is_approved=True,
                                   is_active=True)


class AssociationDetailView(generics.RetrieveAPIView):
    serializer_class = PublicAssociationSerializer
    permission_classes = [permissions.AllowAny]
    queryset = User.objects.filter(role="association", is_approved=True,
                                   is_active=True)


class ContactView(generics.CreateAPIView):
    serializer_class = ContactSerializer
    permission_classes = [permissions.AllowAny]

    def perform_create(self, serializer):
        msg = serializer.save()
        admins = list(User.objects.filter(role="admin", is_active=True)
                      .values_list("email", flat=True))
        if admins:
            send_mail(
                f"Nouveau message de {msg.first_name} {msg.last_name}",
                f"De : {msg.email}\n\n{msg.message}",
                None, admins, fail_silently=True)   