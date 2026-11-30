# Brief n° 10 pour Claude Design : la boutique à la maison

Même direction artistique « Maison de poche » (`design/README.md`) et mêmes règles de la **vue trois quarts** que les briefs n° 6 à 9 :
- cases de 32 × 32 px ;
- ce qui a de la hauteur monte vers le haut de l'écran (1 m ≈ 32 px), avec l'ancrage en bas de l'emprise ;
- contour encre 2 px `#3D3357` (détails 1,5 px), aplats sans dégradé, ombre découpée ;
- 4 vues nommées selon le côté où regarde la face avant ;
- noms de fichiers en français, minuscules, sans accents, avec des tirets bas.

La livraison se fait dans `design/` comme d'habitude : sprites, icônes, `README.md`, `tokens.json` et une planche PNG.

Tout marche déjà dans le jeu avec des dessins provisoires. Les noms ci-dessous sont **ceux que le jeu cherche** : dès qu'un fichier existe, il remplace le dessin provisoire.

## Ce que fait le jeu

- La famille ouvre une **boutique chez elle**. Elle pose un **comptoir** (avec sa caisse) et des **présentoirs** (étagères), dans la nouvelle catégorie « Boutique » du catalogue.
- Elle fabrique ce qu'elle vend :
  - des **tableaux** (au chevalet) ;
  - des **paniers de légumes** (au potager) ;
  - des **gâteaux** (à la cuisinière).
- Les présentoirs montrent les produits en stock, un par étagère.
- Boutique ouverte, des **clients** arrivent par la rue. Ils regardent un présentoir, puis vont au comptoir, où un Mouz de la famille « Tient la boutique » et encaisse.

## À dessiner

- **Comptoir** (2 × 1) :
  - un meuble de magasin avec sa caisse enregistreuse, en Nature, Rétro et Moderne ;
  - les 4 vues (`comptoir_<collection>_<haut|bas|gauche>.svg`, plus `_droite` s'il n'est pas symétrique) ;
  - l'image vue de dessus `comptoir_<collection>.svg` et les vignettes `vignettes/comptoir_<collection>.svg` (104 × 72) ;
  - la face avant est le côté du client ; le vendeur se tient derrière.
- **Présentoir** (1 × 1) :
  - une étagère de boutique à **3 étagères visibles**, en 3 collections, avec les 4 vues, la vue de dessus et les vignettes (`presentoir_…`) ;
  - le jeu pose un produit au milieu de chaque étagère : garde les plateaux à **28, 42 et 56 px du haut** d'une image de 32 × 64 (ou dis-moi les tiens dans le README).
- **Produits** (environ 16 × 14 px, posés sur une étagère, ancrés au centre) :
  - `produit_tableau.svg` : un petit tableau encadré ;
  - `produit_legumes.svg` : un panier de légumes ;
  - `produit_gateau.svg` : un gâteau sur son plateau.
- **Clients** : ce sont des Mouz ordinaires tirés au hasard, rien à dessiner. Si tu veux, un accessoire « cabas » (`personnages/accessoire_client_adulte_<bas|haut|gauche>.svg`, au cadre des calques du corps : 32 × 64, pieds à 48 px du haut) les distinguerait des voisins.
- **Icônes** 24 × 24, encre et blanc :
  - `boutique` (catégorie du catalogue, action « Tenir la boutique », ouvrir ou fermer) ;
  - `prix` (choix des prix) ;
  - `gateau` (action « Faire des gâteaux à vendre ») ;
  - `tableau` et `legumes` (stock).
- **Icône de l'appli** : le jeu s'installe sur l'écran d'accueil d'un téléphone. L'icône provisoire est une maison avec un Mouz (`assets/app/icone.svg`). Propose la tienne en 512 × 512, lisible en tout petit (48 px), coins arrondis inclus.

## La planche de contrôle

`design/apercu_boutique.png` doit montrer :
- une pièce de la maison aménagée en boutique : le comptoir avec un Mouz derrière la caisse, trois présentoirs garnis (tableaux, légumes, gâteaux) et deux clients, l'un devant un présentoir, l'autre au comptoir ;
- le comptoir et le présentoir dans les 3 collections ;
- les 4 vues du présentoir garni.
