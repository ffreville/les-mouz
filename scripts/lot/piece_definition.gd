class_name PieceDefinition
extends Resource
## Une pièce toute faite (outil Pièces du mode Construire) : murs, sol, porte et meubles prêts à poser
## d'un coup. Elle est décrite comme un petit terrain (rez-de-chaussée), construit par
## tools/construire_pieces.gd ; son prix est celui de tout ce qu'elle contient (voir LotPiece).

@export var id: StringName = &"piece"
@export var display_name: String = "Pièce"
@export var description: String = ""
@export var lot: Lot


func price() -> int:
	return LotPiece.from_lot(lot).price()
