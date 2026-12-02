# Brief n° 11 pour Claude Design : les lieux publics

Même direction artistique « Maison de poche » (`design/README.md`) et mêmes règles de la **vue trois quarts** que les briefs n° 6 à 10 :
- cases de 32 × 32 px ;
- ce qui a de la hauteur monte vers le haut de l'écran (1 m ≈ 32 px), avec l'ancrage en bas de l'emprise ;
- contour encre 2 px `#3D3357` (détails 1,5 px), aplats sans dégradé, ombre découpée ;
- 4 vues nommées selon le côté où regarde la face avant ;
- noms de fichiers en français, minuscules, sans accents, avec des tirets bas.

La livraison se fait dans `design/` comme d'habitude : sprites, icônes, `README.md`, `tokens.json` et une planche PNG.

Tout marche déjà dans le jeu avec des dessins provisoires. Les noms ci-dessous sont **ceux que le jeu cherche** : dès qu'un fichier existe, il remplace le dessin provisoire.

## Ce que fait le jeu

- Au bout de la rue, la **place des Tilleuls** a trois lieux publics. On ne peut pas y habiter : on y va **en sortie**, toute la famille ensemble, depuis le téléphone d'un Mouz.
  - **L'Épicerie du coin** : une salle carrelée bordée de **rayons**. « Faire les courses » (40 Mz) remplit le garde-manger de la famille, et les repas à la maison coûtent alors bien moins cher.
  - **Le Café des Lilas** : machines à café, tables, jeux de société, piano et une terrasse. On y retrouve les voisins.
  - **Le Parc et son marché** : allées de gravier, arbres, fleurs, balançoire, hamac, et des **étals de marché** où « Vendre au marché » écoule les produits de la boutique de la famille.
- Les voisins du quartier y passent souvent, et on discute avec eux.
- Les lieux sont construits avec les murs, sols et meubles existants ; il ne manque que ce qui est propre aux lieux publics.

## À dessiner

- **Rayon d'épicerie** (2 × 1) :
  - une étagère de magasin garnie (boîtes, bocaux, fruits, pains), avec une bande de couleur en haut ;
  - collection `nature` seulement : `rayon_nature_<bas|haut|gauche>.svg` (`droite` = miroir de `gauche`) et la vue de dessus `rayon_nature.svg` (64 × 32) ;
  - environ 2 m de haut ; la face avant est le côté où l'on se sert.
- **Étal de marché** (2 × 1) :
  - une table de marché sous un auvent rayé rouge et blanc, avec des cagettes de légumes et de fruits ;
  - collection `nature` seulement : `etal_nature_<bas|haut|gauche>.svg` et la vue de dessus `etal_nature.svg` (64 × 32) ;
  - la face avant est le côté du client ; le marchand se tient derrière.
- **Icônes** 24 × 24, encre et blanc :
  - `sortir` (« Sortir en famille », sur le téléphone) ;
  - `epicerie`, `parc` (les lieux, dans le menu de sortie ; le café a déjà son icône) ;
  - `garde_manger` (le stock de portions, pour plus tard).

## La planche de contrôle

`design/apercu_lieux_publics.png` doit montrer :
- l'épicerie avec ses rayons et une famille qui fait ses courses ;
- le parc avec trois étals garnis et un Mouz qui vend au marché ;
- les rayons et les étals dans leurs 4 vues.
