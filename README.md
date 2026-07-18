# FocusGuard

Application Android Flutter/Kotlin de bien-être numérique inspirée d’une demande
publique Upwork. Ce projet de portfolio n’a pas été commandé ni envoyé au client.

## Fonctionnalités

- Liste des applications réellement installées sur le téléphone.
- Sélection des applications à bloquer.
- Plages horaires et jours personnalisables pour chaque application.
- Limite quotidienne basée sur les statistiques d’utilisation Android.
- Message et icône personnalisés sur l’écran de blocage.
- Liste de domaines bloqués dans les principaux navigateurs Android.
- Rapport quotidien du temps passé par application.
- Activation ou mise en pause globale de la protection.
- Données et détection conservées localement sur l’appareil.

## Autorisations

FocusGuard explique et ouvre deux réglages Android, toujours activés manuellement
par l’utilisateur :

1. **Accès aux données d’utilisation** pour calculer les limites quotidiennes.
2. **Service d’accessibilité** pour identifier l’application au premier plan,
   lire uniquement la barre d’adresse d’un navigateur compatible et afficher
   l’écran de blocage.

Le projet ne transmet aucune statistique ni adresse Web à un serveur.

## Formats de livraison

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

L’installation sur Android se fait avec l’APK placé dans `releases/`.

## Limites honnêtes

- Android et certains fabricants peuvent interrompre les services en arrière-plan ;
  l’utilisateur peut devoir désactiver l’optimisation de batterie pour FocusGuard.
- La détection des domaines dépend de l’exposition de la barre d’adresse au service
  d’accessibilité par le navigateur.
- Une publication Google Play utilisant l’accessibilité doit respecter la politique
  de déclaration et justifier clairement son usage de bien-être numérique.
