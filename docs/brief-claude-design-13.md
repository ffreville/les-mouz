# Brief n° 13 pour Claude Design : l'école

Même direction artistique « Maison de poche » (`design/README.md`) que les briefs précédents :
- contour encre 2 px `#3D3357` (détails 1,5 px), aplats sans dégradé ;
- noms de fichiers en français, minuscules, sans accents, avec des tirets bas.

La livraison se fait dans `design/` comme d'habitude : sprites, vignettes, icônes, `README.md`, `tokens.json` et une planche PNG.

Tout marche déjà dans le jeu avec des dessins provisoires : le bureau d'écolier emprunte les vues du bureau, et les devoirs l'icône « écrire ». Les noms ci-dessous sont **ceux que le jeu cherche** : dès qu'un fichier existe, il remplace le dessin provisoire.

## Ce que fait le jeu

Les enfants et les ados vont maintenant à l'école.

- **Horaires** : du lundi au vendredi, de 8 h à 15 h pour l'école (enfants) et de 8 h à 16 h pour le collège (ados). Ils partent par la rue, comme pour le travail.
- **Notes** : chaque jour d'école donne une note sur 20, selon l'humeur au départ, la fatigue et les devoirs de la veille. La moyenne s'affiche sous le nom (« École · 8 h – 15 h · 13,5 / 20 »).
- **Devoirs** : en rentrant, il y a des devoirs à faire, au bureau, à la table ou au **bureau d'écolier**, un nouvel objet qui donne une meilleure note.
- **Bulletin** : le vendredi, le bulletin tombe (Félicitations, Compliments, Encouragements, Passable, Avertissement). Les bonnes moyennes valent une prime des grands-parents.
- **Objectif** : un nouvel objectif, « Bon élève », pour un bulletin avec félicitations.

## À dessiner

### Le bureau d'écolier (`bureau_ecolier`, 2 × 1 cases, catégorie Chambre)

Un petit bureau d'enfant, plus bas que le bureau adulte :
- une étagère ou un casier sur un côté ;
- dessus : une trousse, des cahiers empilés, une lampe de bureau et un globe ou une règle ;
- une chaise d'enfant glissée dessous.

Il faut les trois collections et les vues trois quarts, aux mêmes formats que le bureau :
- `sprites/bureau_ecolier_<collection>_<vue>.svg`, avec les collections `nature`, `retro`, `moderne` et les vues `bas`, `haut`, `gauche` (et `droite` s'il n'est pas symétrique) ;
- les vues de dessus `sprites/bureau_ecolier_<collection>.svg` ;
- les vignettes du catalogue `vignettes/bureau_ecolier_<collection>.svg`, en 104 × 72.

L'esprit de chaque collection :
- **Nature** : bois clair et casier en osier ;
- **Rétro** : pupitre d'écolier à abattant, encrier, cartable en cuir ;
- **Moderne** : plateau blanc, pieds colorés, lampe articulée.

### Icônes 24 × 24, encre et blanc

- `devoirs` : action « Faire ses devoirs », un cahier ouvert avec un crayon ;
- `ecole` : statut « À l'école », un petit bâtiment d'école avec sa cloche, ou un cartable ;
- `bulletin` : le bulletin du vendredi, une feuille avec une note entourée ;
- `bon_eleve` : l'objectif « Bon élève », une étoile sur un cahier ou une médaille.

## La planche de contrôle

`design/apercu_ecole.png` doit montrer :
- une chambre d'enfant avec le bureau d'écolier dans les trois collections et ses vues ;
- un enfant assis au bureau en train de faire ses devoirs ;
- les quatre icônes à 24 px et à 48 px, en encre et en blanc.
