extends Resource

# Algo que se vende en la tienda. Los de la carpeta Articulos se pueden editar en el Inspector

@export var clave: StringName # Con este nombre se guarda en la partida
@export var nombre: String
@export var clase: String
@export var precio: int
@export var para_siempre: bool # Solo se compra una vez: si ya lo tiene, no vuelve a salir
@export_multiline var detalle: String
@export var gracias: String # Lo que dice el vendedor al venderlo
@export var icono: Texture2D # Dos cuadros: normal y elegido
