# MISSION hors ligne

Ce lecteur de démonstration autonome s’installe à côté du client Flutter. Il sert à tester gratuitement la lecture et les quiz sur un appareil sans compte, sans paiement et sans contacter de serveur. Il reprend les textes des 599 activités, 670 QCM et 431 questions courtes à autocorriger. Les simulations, les documents numérisés et les fonctions connectées restent dans le client complet.

Le bouton **Effacer la séance** remet les filtres et les résultats à zéro. Une fermeture complète du lecteur efface également la séance. Les réglages de l’appareil, du navigateur et du clavier restent indépendants du lecteur. Éviter toute saisie personnelle.

## Utilisation

- Sur ordinateur, ouvrir le fichier HTML dans un navigateur autorisant le JavaScript local. Certains navigateurs et lecteurs intégrés bloquent les scripts dans les fichiers téléchargés.
- Sur Android, l’APK de test utilise un identifiant distinct et le WebView du téléphone. Utiliser un appareil de test à jour. Le paquet n’a aucune permission réseau. Le navigateur intégré doit prendre en charge JavaScript ES2019.
- Choisir un niveau, puis une série en terminale. Les activités générales sans série restent disponibles. Chaque cours propose un quiz. Le défi express sélectionne au plus cinq questions dans les résultats filtrés.

## Reconstruction depuis la racine

```sh
python3 offline/build.py MISSION-Hors-ligne.html
python3 -m unittest test_offline test_audit_catalogue
python3 offline/check.py MISSION-Hors-ligne.html
bash offline/android.sh /chemin/vers/dossier-de-sortie
```

Le test de navigateur utilise Playwright et Chromium. Il fournit les octets du fichier en mémoire à une adresse fictive interceptée, réseau désactivé. Il vérifie les parcours et les corrigés affichés. Il ne vérifie pas le comportement du gestionnaire de fichiers ou du WebView d’un téléphone réel.

La construction Android utilise le SDK 36, les Build Tools 36.0.0, un JDK récent et le keystore de débogage Android standard. L’APK est signé pour la recette uniquement. La réussite des contrôles ne vaut ni visa pédagogique, ni homologation commerciale, ni audit de protection des données, ni essai de capacité du service national.
