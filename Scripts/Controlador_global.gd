extends Node

signal muertes_actualizado
signal dinero_actualizado
signal compras_actualizadas # La escena principal guarda la partida

var muertes: int
var nivel: int

# --- El dinero de la tienda ---
var total: int # Monedas de los niveles que ya paso. Se pierden al morir
var del_nivel: int # Las que lleva juntadas en este intento
var gastado: int # Cuantas de este nivel ya gasto. Aunque muera y las vuelva a juntar, ya no valen dinero
var nivel_de_compra: int # El nivel en el que compro algo. Si muere, ahi ya no vuelve a salir la tienda
var compras: Dictionary = {} # Lo que compro y todavia no gasta, con cuantos tiene de cada cosa

func sumar_muertes():
	muertes+= 1
	muertes_actualizado.emit()

# En cada inicio y en cada reinicio
func empezar_nivel(numero: int) -> void:
	nivel = numero
	del_nivel = 0
	if numero != nivel_de_compra:
		nivel_de_compra = 0
		gastado = 0
	dinero_actualizado.emit()

func juntar_moneda() -> void:
	del_nivel += 1
	dinero_actualizado.emit()

# Las del nivel que todavia valen dinero
func valen_del_nivel() -> int:
	return maxi(del_nivel - gastado, 0)

func dinero() -> int:
	return total + valen_del_nivel()

# Al pasar el nivel, sus monedas se suman al total
func ganar_nivel() -> void:
	total += valen_del_nivel()
	del_nivel = 0
	gastado = 0
	nivel_de_compra = 0
	dinero_actualizado.emit()

# Al morir pierde todo el total. Con la alforja, solo una moneda. Las del nivel se pierden siempre
func perder_dinero() -> void:
	total = maxi(total - 1, 0) if tiene(&"alforja") else 0
	del_nivel = 0
	dinero_actualizado.emit()

# --- Lo que compro ---

func tiene(clave: StringName) -> bool:
	return compras.get(clave, 0) > 0

# Primero gasta las monedas de los niveles anteriores, y luego las de este
func comprar(clave: StringName, precio: int) -> bool:
	if precio > dinero():
		return false
	var de_antes := mini(total, precio)
	total -= de_antes
	gastado += precio - de_antes
	nivel_de_compra = nivel
	compras[clave] = compras.get(clave, 0) + 1
	dinero_actualizado.emit()
	compras_actualizadas.emit()
	return true

func gastar(clave: StringName) -> void:
	compras[clave] = compras.get(clave, 0) - 1
	if compras[clave] <= 0:
		compras.erase(clave)
	compras_actualizadas.emit()
