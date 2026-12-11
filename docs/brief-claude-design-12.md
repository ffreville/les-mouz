# Brief n° 12 pour Claude Design : copier, déplacer et pièces toutes faites

Même direction artistique « Maison de poche » (`design/README.md`) que les briefs précédents :
- contour encre 2 px `#3D3357` (détails 1,5 px), aplats sans dégradé ;
- noms de fichiers en français, minuscules, sans accents, avec des tirets bas.

La livraison se fait dans `design/` comme d'habitude : icônes, vignettes, `README.md`, `tokens.json` et une planche PNG.

Tout marche déjà dans le jeu avec des dessins provisoires. Les noms ci-dessous sont **ceux que le jeu cherche** : dès qu'un fichier existe, il remplace le dessin provisoire.

## Ce que fait le jeu

Le mode Construire a deux nouveaux outils.

- **Sélection** :
  - on glisse un rectangle sur une pièce ou un coin de la maison ;
  - un menu propose de **copier** ce qu'il contient (murs, sols, portes, fenêtres, papiers peints et meubles, au prix du catalogue), de le **déplacer** (gratuit) ou de le **revendre** ;
  - le morceau suit la souris ou le doigt, et se tourne d'un quart de tour.
- **Pièces** : cinq pièces toutes faites, à poser d'un coup :
  - cuisine équipée (6 × 4) ;
  - salle de bain (4 × 3) ;
  - chambre (5 × 4) ;
  - salon (6 × 5) ;
  - coin jardin (5 × 3, sans murs).

  Le panneau de l'outil les montre en cartes : une vignette, le nom et le prix.

## À dessiner

- **Icônes** 24 × 24, encre et blanc :
  - `selection` (outil Sélection : un cadre en pointillés avec des poignées) ;
  - `pieces` (outil Pièces : un plan de pièce meublée, ou des blocs de pièces) ;
  - `copier` (« Copier », dans le menu de la sélection).
- **Vignettes des pièces toutes faites** : `vignettes/piece_<id>.svg`, en 104 × 72, comme les vignettes du catalogue. Ce sont des vues trois quarts de la pièce meublée, en collection Nature, vue de face, murs baissés. Les identifiants sont `cuisine`, `salle_de_bain`, `chambre`, `salon` et `coin_jardin`. Leur contenu :
  - **cuisine** : frigo, cuisinière et plan de travail contre le mur du fond ; table et deux chaises ; sol carrelé ; une fenêtre et une porte ;
  - **salle de bain** : lavabo, douche et toilettes ; faïence ; une porte ;
  - **chambre** : grand lit, table de nuit, lampe sur pied et commode ; moquette ;
  - **salon** : télé au fond, plante, table basse, canapé face à la télé et fauteuil ; parquet ; grande fenêtre ;
  - **coin jardin** : terrasse en bois, salon de jardin, barbecue et massif de fleurs, sans murs.

## La planche de contrôle

`design/apercu_selection_pieces.png` doit montrer :
- le panneau Construire avec les outils Sélection et Pièces, et les cinq cartes de pièces ;
- une chambre encadrée par la sélection, avec le menu Copier / Déplacer / Revendre ;
- la même chambre en main, tournée d'un quart de tour, au-dessus du jardin.
