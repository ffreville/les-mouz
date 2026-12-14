# Brief n° 14 pour Claude Design : la pierre tombale et les besoins au plus bas

La direction artistique reste « Maison de poche » (`design/README.md`), comme pour les briefs précédents :
- contour encre de 2 px `#3D3357` (1,5 px pour les détails), aplats sans dégradé ;
- noms de fichiers en français, en minuscules, sans accents, avec des tirets bas.

La livraison se fait dans `design/`, comme d'habitude : sprites, vignettes, icônes, `README.md`, `tokens.json` et une planche PNG.

Tout marche déjà dans le jeu avec des dessins provisoires faits à la main. Pour la tombe, les noms de fichiers ci-dessous sont ceux que le jeu cherche : dès qu'un fichier existe, il remplace le dessin provisoire. Les icônes seront branchées à l'intégration.

Le ton reste celui du jeu : doux, familial, un peu tendre. Rien de macabre : pas de crâne, pas d'os, pas de croix noire.

## Ce que fait le jeu

Les besoins au plus bas ont maintenant des conséquences.

- **Épuisement** : quand l'énergie tombe à zéro, le Mouz s'évanouit là où il est, allongé par terre pendant deux heures, puis se relève fatigué.
- **Faim** : quand la faim tombe à zéro, le Mouz commence à mourir de faim. Au bout de 12 heures, il est très faible ; au bout de 24 heures sans manger, il meurt.
- **Deuil** : à sa mort, la famille est en deuil. Une **pierre tombale** à son nom apparaît dans le jardin (« Ici repose Louise, morte de faim le jour 12 »). On peut s'y **recueillir**, ce qui remonte le plaisir et le social.
- **Fin de famille** : quand il ne reste plus personne, la maison est remise en vente, avec la tombe.
- **Réglage** : la mort se désactive dans le menu du jeu (« Mort des Mouz : non »). L'évanouissement, lui, reste.

## À dessiner

### La pierre tombale (`tombe`, 1 × 1 case, collection `pierre`)

Une petite stèle arrondie en pierre grise et douce, posée sur un carré d'herbe, avec :
- quelques fleurs au pied (deux ou trois couleurs de la palette) ;
- un motif gravé discret sur la stèle : un cœur, une fleur ou une petite étoile ;
- deux lignes gravées pour le nom, sans texte lisible.

Elle n'est pas vendue au catalogue, mais on peut la déplacer.

Les fichiers à livrer :
- les vues trois quarts `sprites/tombe_pierre_<vue>.svg`, avec les vues `bas`, `haut` et `gauche` (la vue `droite` est le miroir de `gauche`) ;
- la vue de dessus `sprites/tombe_pierre.svg`, en 32 × 32 ;
- la vignette `vignettes/tombe_pierre.svg`, en 104 × 72 (pour le menu Acheter, quand on la déplace).

La vue `haut` montre le dos de la stèle, sans gravure.

Le format est celui des petits objets du jardin (bonhomme de neige, plante) : 32 px de large, et une hauteur libre, avec les pieds de l'objet au bas de la case. Les dessins provisoires sont dans `assets/sprites/tombe_pierre*.svg`.

### Icônes 24 × 24, en encre et en blanc

- `se_recueillir` : l'action « Se recueillir », une fleur posée, ou deux mains jointes au-dessus d'une fleur (elle utilise aujourd'hui l'icône « fleurs ») ;
- `evanoui` : le statut « évanoui », un Mouz allongé avec des petites étoiles au-dessus de la tête ;
- `deuil` : le message de deuil, une fleur qui penche ou un cœur avec une larme ;
- `affame` : « meurt de faim », une assiette vide avec un point d'exclamation.

## La planche de contrôle

`design/apercu_tombe.png` doit montrer :
- la pierre tombale dans ses trois vues, dans un coin de jardin ;
- un Mouz adulte debout devant elle, qui se recueille ;
- les quatre icônes en 24 px et en 48 px, en encre et en blanc.
