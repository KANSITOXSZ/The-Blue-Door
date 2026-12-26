extends Node2D

# The Blue Door - Beta 5.1.6 (IA de bots en RACE y PVP). Base 5.1.5: spawn colectivo conectado y navegación autónoma de bots.

# Icono Wi-Fi animado del lobby: las ondas se iluminan de arriba hacia abajo.
# Texto del código con entrada en ola: cada carácter aparece de izquierda
# a derecha, sube, baja y termina exactamente en su posición original.
class WaveCodeText extends Control:
	var etiquetas: Array[Label] = []
	var texto_codigo := ""
	var tamano_fuente := 27
	var ancho_caracter := 20.0

	func establecer_codigo(codigo: String, animar: bool = true):
		texto_codigo = codigo
		for etiqueta_existente in etiquetas:
			if is_instance_valid(etiqueta_existente):
				etiqueta_existente.queue_free()
		etiquetas.clear()

		var ancho_total := maxf(1.0, float(codigo.length()) * ancho_caracter)
		custom_minimum_size = Vector2(ancho_total, 44.0)
		size = custom_minimum_size

		for i in range(codigo.length()):
			var caracter = Label.new()
			caracter.text = codigo.substr(i, 1)
			caracter.position = Vector2(float(i) * ancho_caracter, 0.0)
			caracter.size = Vector2(ancho_caracter + 3.0, 42.0)
			caracter.add_theme_font_size_override("font_size", tamano_fuente)
			caracter.modulate = Color(1.0, 0.84, 0.12, 1.0 if not animar else 0.0)
			caracter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			caracter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			caracter.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(caracter)
			etiquetas.append(caracter)

			if animar:
				var posicion_final := Vector2(float(i) * ancho_caracter, 0.0)
				caracter.position = posicion_final + Vector2(0.0, 13.0)
				var anim_caracter = create_tween()
				anim_caracter.set_parallel(true)
				anim_caracter.tween_property(caracter, "modulate:a", 1.0, 0.16).set_delay(float(i) * 0.075)
				anim_caracter.tween_property(caracter, "position:y", -7.0, 0.16).set_delay(float(i) * 0.075).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
				anim_caracter.set_parallel(false)
				anim_caracter.tween_property(caracter, "position:y", 0.0, 0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).set_delay(0.02)


# Fondo ambiental ligero del menú: partículas suaves y líneas de luz.
# Se actualiza a 30 Hz para dar vida al menú sin cargar innecesariamente el juego.
class MenuAmbientFX extends Control:
	var particulas: Array[Dictionary] = []
	var acumulador := 0.0
	var tiempo := 0.0

	func _ready():
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		for i in range(26):
			particulas.append({
				"pos": Vector2(randf_range(0.0, 1152.0), randf_range(0.0, 640.0)),
				"radio": randf_range(1.0, 2.6),
				"vel": randf_range(7.0, 20.0),
				"fase": randf_range(0.0, TAU)
			})

	func _process(delta):
		acumulador += delta
		if acumulador < 0.033:
			return
		var paso = acumulador
		acumulador = 0.0
		tiempo += paso
		for particula in particulas:
			var p: Vector2 = particula["pos"]
			p.y -= float(particula["vel"]) * paso
			p.x += sin(tiempo * 0.55 + float(particula["fase"])) * 4.0 * paso
			if p.y < -8.0:
				p.y = size.y + 8.0
				p.x = randf_range(0.0, size.x)
			if p.x < -8.0:
				p.x = size.x + 8.0
			elif p.x > size.x + 8.0:
				p.x = -8.0
			particula["pos"] = p
		queue_redraw()

	func _draw():
		# Líneas muy tenues que aportan profundidad sin tapar los controles.
		var ancho = size.x
		var alto = size.y
		for i in range(1, 7):
			var y = float(i) * alto / 7.0
			draw_line(Vector2(0.0, y), Vector2(ancho, y), Color(0.08, 0.28, 0.42, 0.055), 1.0)
		for particula in particulas:
			var p: Vector2 = particula["pos"]
			var pulso = 0.55 + 0.45 * sin(tiempo * 1.4 + float(particula["fase"]))
			var alpha = 0.12 + pulso * 0.22
			var radio = float(particula["radio"])
			draw_circle(p, radio * 2.2, Color(0.04, 0.48, 0.82, alpha * 0.22))
			draw_circle(p, radio, Color(0.35, 0.78, 1.0, alpha))


var plantilla_pared = preload("res://pared.tscn")

# ==========================================
# CONFIGURACIÓN Y VARIABLES DEL JUEGO
# ==========================================
var nivel_actual = 1
var nivel_final = 45          # Al terminar este nivel se acaba la Alpha (3.7.4: ahora son 45 niveles)
var nivel_armas = 36          # Desde este nivel tienes la pistola (niveles 36 a 40)
var nivel_dash = 38           # Desde este nivel tienes el dash
var nivel_jefe = 40           # Nivel del slime gigante
var nivel_slime = 26          # Niveles 26 a 35: slimes y bloques fantasma
var nivel_slime2 = 41         # Niveles 41 a 45 (NUEVOS): slimes de 1 solo uso + oscuridad + fuego
var nivel_fuego = 31          # Desde este nivel hay bloques de fuego en el camino del disparo
var nivel_corazones = 11      # Desde este nivel se activan corazones y bloques rojos
var nivel_oscuridad = 16      # Desde este nivel todo está oscuro y hace falta la linterna
var nivel_memoria = 21        # Niveles 21 a 25: al tomar la linterna se ve el mapa 3 s y hay que memorizarlo
var tamaño_bloque = 64
var columnas = 18
var filas = 10

var jugador: CharacterBody2D
var puerta: Area2D
var texto_nivel: Label
var capa_interfaz: CanvasLayer
var menu_capa: CanvasLayer      # menú principal (se borra al elegir dispositivo)
var menu_caja: VBoxContainer    # contenido del menú (cambia entre pantallas)
var menu_animaciones_activas = true  # efectos ligeros: solo se usan mientras el menú está abierto
var menu_transicion_activa = false
var flash_visual: ColorRect
var flash_visual_tween: Tween
var pulso_vida_baja: ColorRect
var tiempo_pulso_vida_baja := 0.0
var rojos_cache: Array = []  # Peligros del nivel, cacheados para evitar consultas al SceneTree cada frame.


# Transición cinematográfica entre pantallas del menú.
# El título y la puerta se duplican como elementos temporales para permanecer quietos
# mientras el resto del menú desaparece. El botón pulsado crece y baja bajo el título.
func _transicionar_menu(destino: Callable, boton: Button = null):
	if menu_transicion_activa or not is_instance_valid(menu_capa) or not is_instance_valid(menu_caja):
		return
	menu_transicion_activa = true

	var capa_anim = Control.new()
	capa_anim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	capa_anim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_anim.process_mode = Node.PROCESS_MODE_ALWAYS
	menu_capa.add_child(capa_anim)

	var copia_titulo: Control = null
	var copia_puerta: Control = null
	var copia_boton: Control = null
	var rect_titulo := Rect2()
	var rect_puerta := Rect2()

	# Captura la identidad visual del menú principal, si está presente.
	for hijo in menu_caja.get_children():
		if hijo is Label and hijo.text == "THE BLUE DOOR":
			copia_titulo = hijo.duplicate() as Control
			rect_titulo = hijo.get_global_rect()
		elif hijo is ColorRect and hijo.color.r < 0.1 and hijo.color.g > 0.3 and hijo.color.b > 0.7:
			copia_puerta = hijo.duplicate() as Control
			rect_puerta = hijo.get_global_rect()

	if is_instance_valid(copia_puerta):
		capa_anim.add_child(copia_puerta)
		copia_puerta.position = rect_puerta.position
		copia_puerta.size = rect_puerta.size
	if is_instance_valid(copia_titulo):
		capa_anim.add_child(copia_titulo)
		copia_titulo.position = rect_titulo.position
		copia_titulo.size = rect_titulo.size

	# El botón pulsado se anima como una copia para que el cambio de pantalla
	# pueda reconstruir el menú sin interrumpir el movimiento.
	if is_instance_valid(boton):
		var rect_boton = boton.get_global_rect()
		copia_boton = boton.duplicate() as Control
		capa_anim.add_child(copia_boton)
		copia_boton.position = rect_boton.position
		copia_boton.size = rect_boton.size
		copia_boton.pivot_offset = copia_boton.size * 0.5
		copia_boton.scale = Vector2.ONE

	# Todo el contenido actual se desvanece; las copias de título y puerta quedan quietas.
	var salida = create_tween()
	salida.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	for hijo in menu_caja.get_children():
		salida.parallel().tween_property(hijo, "modulate:a", 0.0, 0.48).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	if is_instance_valid(copia_boton):
		var centro_x = get_viewport_rect().size.x * 0.5 - copia_boton.size.x * 0.5
		var destino_y = rect_titulo.end.y + 18.0 if rect_titulo.size.y > 0.0 else get_viewport_rect().size.y * 0.5
		var agrandar = capa_anim.create_tween()
		agrandar.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		agrandar.tween_property(copia_boton, "scale", Vector2(1.13, 1.13), 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		agrandar.tween_property(copia_boton, "position", Vector2(centro_x, destino_y), 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		agrandar.tween_property(copia_boton, "scale", Vector2.ONE, 0.38).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	await get_tree().create_timer(1.24).timeout
	destino.call()

	# La nueva pantalla aparece detrás de la composición; después se retira suavemente.
	var entrada = capa_anim.create_tween()
	entrada.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	entrada.tween_property(capa_anim, "modulate:a", 0.0, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await entrada.finished
	if is_instance_valid(capa_anim):
		capa_anim.queue_free()
	menu_transicion_activa = false


# Velocidad del personaje según el dispositivo elegido en el menú
# (igual en PC y teléfono: más lento en los niveles 11 a 15 y 21 a 25, donde se pierde fácil)
var velocidad_normal = 300.0
var velocidad_lenta = 220.0
var nivel_lento_desde = 11
var nivel_lento_hasta = 15
var nivel_lento2_desde = 21
var nivel_lento2_hasta = 25
var velocidad_jugador = 300.0

# Corazones
var corazones_max = 3
var corazones = 3
var corazones_visuales: Array = []
var contenedor_corazones: Node2D
var tiempo_invulnerable = 0.0   # segundos de invencibilidad que quedan
var reiniciando = false         # evita recibir daño mientras se reinicia el nivel
var frames_gracia = 0           # pasos de física sin daño tras generar un nivel
var texto_invencible: Label
var texto_warning: Label
var tiene_dorado = false        # true cuando recoges el corazón dorado del nivel 10
var hay_secreto = false         # true si el nivel actual tiene el bloque traspasable
var celda_secreta = Vector2i.ZERO
var ultimo_toque_arriba = -10000  # milisegundos de la última pulsación de flecha arriba

# Oscuridad y linterna
var oscuridad: CanvasModulate
var luz_jugador: PointLight2D
var tiene_linterna = false

# Niveles de memoria (21 a 25)
var tiempo_memoria = 3.0        # segundos que se ve el mapa al tomar la linterna
var tiempo_revelado = 0.0       # segundos de visibilidad que quedan
var texto_memoria: Label

# Logros (se guardan en el dispositivo, así que no se pierden al cerrar el juego)
const ARCHIVO_LOGROS = "user://logros.cfg"
var logro_end = false           # logro "¿End?": terminar la Alpha
var logro_gold = false          # logro "Gold": conseguir el corazón dorado
var logro_modder = false        # logro "Modder": instalar cualquier mod
var logro_hitbox = false        # logro "Hitbox master": pasar los niveles 11 a 15 sin perder corazones rojos
var dano_en_rojos = false       # true si perdiste un corazón rojo en los niveles 11 a 15
var logro_hitbox2 = false       # logro "Hitbox master II": pasar los niveles 21 a 25 (oscuridad con fuego) sin perder corazones rojos
var dano_en_rojos2 = false      # true si perdiste un corazón rojo en los niveles 21 a 25 (el daño al corazón dorado no cuenta)
var tutorial_dash_completo = false  # true cuando ya esquivaste las 5 balas del nivel 39 (no se repite nunca más)
var boton_z: TouchScreenButton  # botón "Z" arriba a la izquierda (abre la consola en teléfono, solo para el dueño)
var nombre_bloqueado = false    # true cuando confirmas el nombre con el check (ya no se puede cambiar)
var boton_check: Button
var boton_login: Button
var boton_registro: Button
var boton_cerrar: Button
var cerrando_sesion = false

# Consola de comandos (tecla Z) y modo debug
var logro_door = false          # logro "Door": hacer click en la puerta del menú principal

# Partida guardada y menú de pausa
const ARCHIVO_PARTIDA = "user://partida.cfg"
var dispositivo_actual = "pc"   # opción elegida en el menú (pc / laptop / telefono). Laptop = PC con aimbot en PVP
var partida_en_curso = false    # true mientras se juega (para guardar al salir o cerrar el juego)
var pausa_capa: CanvasLayer
var boton_pausa: Button         # botón de pausa "||" (solo en la opción de teléfono)
var consola_capa: CanvasLayer

# Slime (niveles 26 a 35): empuja contra un slime y suéltalo. Cuanto más tiempo cargues, más lejos sales disparado
var tiempo_slime = 3.0           # a los 3 s sale disparado solo (fuerza máxima)
var velocidad_impulso = 1000.0   # velocidad del disparo
var tiempos_impulso = [0.35, 0.6, 0.8]  # 1 s, 2 s y 3 s de carga = unos 350, 600 y 800 píxeles
var slime_actual: Node = null    # slime contra el que estás empujando
var slime_dir = Vector2.ZERO     # dirección en la que empujas
var slime_tiempo = 0.0           # segundos que llevas cargando
var impulsando = false           # true mientras sales disparado
var texto_slime: Label           # contador sobre el personaje
var texto_tutorial: Label        # mini tutorial del nivel 26

# Romper paredes (solo niveles 41 a 45) y logro "Rompe piedras"
# Los slimes de estos niveles son de 1 solo uso. Si fallas, te acercas al muro de tu sala
# y te echas hacia atrás y hacia adelante 3 veces para romper un bloque.
const PIEDRAS_PARA_LOGRO = 20
const PIEDRAS_PARA_MINERO = 100   # logro "Minero": desbloquea el accesorio Minero (el pico)
var piedras_rotas = 0            # total acumulado entre niveles y partidas (se guarda en el dispositivo)
var logro_pistolas = false       # acabar la Alpha matando a todos los slimes sin recibir daño: desbloquea el accesorio Pistolas dobles
var run_limpia = true            # true mientras no hayas recibido daño ni dejado un slime vivo en esta partida
var logro_minero = false         # logro "Minero": romper 100 bloques en total (desbloquea el mod Minero)
var logro_sticky = false         # logro "Sticky situation": 50 slimes seguidos sin fallar
var racha_slime = 0               # slimes seguidos sin fallar (suma entre niveles; un fallo o un daño la reinicia)
var vuelo_cruzo = false           # true si el disparo actual cruzó un bloque fantasma (o llegó a la linterna)
const RACHA_PARA_LOGRO = 50
var logro_piedras = false        # logro "Rompe piedras": romper 20 bloques
var golpes_para_romper = 3
var puertas_nivel: Array = []    # columnas de los muros del nivel de slime actual
var slimes_usados_col = {}       # columnas de los slimes que ya se gastaron
var picados_nivel = 0              # bloques que ya rompiste con el pico en este nivel (niveles normales)
const PICOS_POR_NIVEL = 3         # con el pico, en niveles normales solo puedes romper 3 bloques
var slimes_usados_id = {}        # niveles 41 a 45: ids de los slimes ya gastados
var spawn_libre = Vector2.ZERO   # si no es cero, donde aparece el jugador (niveles 41 a 45)
var pared_golpeada: Node = null
var golpes_pared = 0
var golpe_listo = true           # true cuando ya retrocediste y puedes dar otro golpe
var empujando_pared = false
var dir_golpe = Vector2.ZERO
var tiempo_golpe = 0.0

# Pistola, dash y jefe (niveles 36 a 40)
var logro_mochila = false         # puerta roja: desbloquea el accesorio Mochila
var partidas_para_roja = randi_range(1, 10)  # la puerta roja sale cada 1 a 10 partidas
var puerta_roja_activa = false
var puerta_roja_entrando = false
var mochila_linterna = false      # ya llevas la linterna en la mochila (desde el primer nivel con linterna)
var mochila_capa: CanvasLayer
var sandwiches = 0               # sándwiches guardados en la mochila (invencibilidad 4 s y +1 corazón)
var texto_sandwich: Label
var boton_sandwich: TouchScreenButton
var kkk_desbloqueado = false     # mod The TRIPLE K (puerta dorada del nivel 1)
var puerta_k_activa = false      # esta partida tiene la puerta dorada en el nivel 1
var puerta_k_entrando = false
var logro_slimekiller = false    # logro "Slime killer": matar al slime gigante del nivel 40
var tiene_arma = false
var tiene_dash = false
var mirando = Vector2.RIGHT      # hacia dónde mira el personaje (dirección del disparo y del dash)
var arma_nodo: Node2D            # dibujo de la pistola pegada al personaje
var sprite_jugador: Sprite2D
var fuego_cd = 0.0               # espera entre disparos
var fuego_tactil = false         # botón F pulsado (teléfono)
var aimbot_automatico = true     # true: en teléfono dispara solo al ver un objetivo; false: solo al pulsar F
var rango_aimbot = 600.0         # distancia máxima del aimbot (píxeles)
var dash_cd = 0.0                # espera entre dashes
var dash_activo = 0.0            # segundos de invencibilidad que quedan del dash
var boton_dash: TouchScreenButton
var boton_fuego: TouchScreenButton
var script_proyectil: GDScript
var jefe: Area2D = null
var jefe_vivo = false
var jefe_vida_max = 40
var jefe_vida = 40
var jefe_tiempo = 0.0
var jefe_cd = 2.0
var jefe_barra_fondo: ColorRect
var jefe_barra: ColorRect
var jefe_nombre: Label
var tutorial_dash_tiempo = 0.0
var tutorial_dash_esquivadas = 0
var tutorial_dash_activo = false
var tutorial_dash_total = 5          # balas que hay que esquivar con dash
var tutorial_dash_intervalo = 3.0    # segundos entre cada bala del tutorial
var consola_aviso: Label
var consola_pausa_previa = false
var consola_en_mp = false
var debug_activo = false        # true: atraviesas paredes y los rojos no hacen daño
var texto_debug: Label

# Nombre de usuario (máximo 10 letras, se escribe en el menú arriba a la izquierda)
var nombre_usuario = ""
var campo_nombre: LineEdit

# Mods: "base" = juego sin mods. Los demás hay que instalarlos desde la pestaña MODS.
var mod_activo = "base"
var mods_instalados: Array = ["base"]
var pagina_mods = 0
var lista_mods = [
	{
		"id": "base", "letras": "BASE", "nombre": "Base",
		"desc": "The base game, no mods",
		"fondo": Color(0.85, 0.85, 0.85), "texto": Color(0, 0, 0),
	},
	{
		"id": "ilp", "letras": "ILP", "nombre": "I love pink",
		"desc": "White blocks turn pink :3, red blocks turn purple >:3 and slimes turn sky blue",
		"fondo": Color(1, 0.55, 0.75), "texto": Color(0.3, 0.05, 0.2),
	},
	{
		"id": "ily", "letras": "ILY", "nombre": "I love yellow",
		"desc": "White blocks turn yellow, red blocks turn orange and slimes turn lime",
		"fondo": Color(0.93, 0.85, 0.5), "texto": Color(0.3, 0.2, 0),
	},
	{
		"id": "ilg", "letras": "ILG", "nombre": "I love green",
		"desc": "White blocks turn dark green, red blocks turn light green and slimes turn teal",
		"fondo": Color(0.1, 0.4, 0.15), "texto": Color(0.85, 1, 0.85),
	},
	{
		"id": "ilb", "letras": "ILB", "nombre": "I love blue",
		"desc": "White blocks turn very dark blue, red blocks turn dark sky blue and slimes turn violet",
		"fondo": Color(0.02, 0.05, 0.2), "texto": Color(0.5, 0.7, 1),
	},
	{
		"id": "kkk", "letras": "KKK", "nombre": "The TRIPLE K",
		"desc": "Normal blocks are black with a white K, bad blocks are the opposite",
		"fondo": Color(0, 0, 0), "texto": Color(1, 1, 1),
	},
	{
		"id": "ils", "letras": "ILS", "nombre": "I LOVE SLIME",
		"desc": "White blocks use the green slime model, red blocks and shots use red slime models",
		"fondo": Color(0.25, 0.85, 0.3), "texto": Color(0.05, 0.2, 0.05),
	},

]

# ACCESORIOS: cosas que llevas puestas. No cambian los bloques, así que se combinan con cualquier mod.
var accesorio_activo = ""
var lista_accesorios = [
	{
		"id": "minero", "letras": "MIN", "nombre": "Miner",
		"desc": "A pickaxe appears next to your character",
		"fondo": Color(0.45, 0.3, 0.15), "texto": Color(0.95, 0.88, 0.7),
	},
	{
		"id": "pistolas", "letras": "2x", "nombre": "Dual pistols",
		"desc": "Two pistols",
		"fondo": Color(0.1, 0.1, 0.12), "texto": Color(0.9, 0.9, 0.9),
	},
	{
		"id": "mochila", "letras": "BAG", "nombre": "Backpack",
		"desc": "Keeps your items",
		"fondo": Color(0.55, 0.3, 0.12), "texto": Color(1, 0.9, 0.8),
	},
]

# Controles táctiles: true = solo se ven en teléfonos; false = se ven siempre (útil para probar)
var botones_solo_en_movil = false

# Guarda las alturas del camino del nivel anterior para que el nuevo sea distinto
var ultimo_camino: Array = []

# ==========================================
# IDIOMAS (Español / English / Русский)
# ==========================================
# Todos los textos del juego salen de esta tabla: t("clave") devuelve el texto en el idioma elegido.
# El idioma se elige con el globo de texto (arriba a la derecha del menú) y queda guardado en el dispositivo.
# La primera vez usa el idioma del sistema (español o ruso si el dispositivo está en ese idioma; si no, inglés).
# Dueño del juego: escribir CLAVE_DUENO como nombre de usuario lo cambia a NOMBRE_DUENO,
# y solo ese nombre tiene consola. Entrar 10 veces seguidas a Mods desbloquea el cambio de nombre.
const CLAVE_DUENO = "zzxdd"
# Contraseña del dueño: solo se guarda su huella (SHA-256), nunca la contraseña en sí
const HUELLA_DUENO = "e8f4b035bcdb19ec3ca3bd9f907018299eee2d08d8f22e291763e45618e390de"
const NOMBRE_DUENO = "KANSITOXSZ"
const ENTRADAS_PARA_CAMBIAR_NOMBRE = 10
var entradas_mods_seguidas = 0
var aviso_nombre_pendiente = false

const IDIOMAS = ["es", "en", "ru"]
const NOMBRES_IDIOMA = {"es": "Español", "en": "English", "ru": "Русский"}
var idioma = "es" if OS.get_locale_language() == "es" else ("ru" if OS.get_locale_language() == "ru" else "en")
var boton_idioma: Button
var panel_idioma: PanelContainer
var botones_idioma = {}

const TEXTOS = {
	"en": {
		"level": "LEVEL",
		"warning": "WARNING",
		"big_slime": "BIG SLIME",
		"username": "Username",
		"confirm_name": "Confirm name (it can't be changed later)",
		"language": "Language",
		"achievements": "ACHIEVEMENTS",
		"play": "PLAY",
		"mods": "MODS",
		"exit_game": "EXIT",
		"back": "BACK",
		"unlock_door": "ACHIEVEMENT UNLOCKED: Door",
		"unlock_modder": "ACHIEVEMENT UNLOCKED: Modder",
		"name_unlocked": "USERNAME UNLOCKED: you can change it now",
		"mods_title": "MODS  %d/2",
		"achievements_title": "ACHIEVEMENTS  %d/3",
		"mod_locked_desc": "Kill the big slime to unlock this mod",
		"mod_locked_btn": "LOCKED",
		"mod_active": "ACTIVE",
		"mod_use": "USE",
		"mod_install": "INSTALL",
		"mod_base_n": "Base",
		"mod_base_d": "The base game, no mods",
		"mod_ilp_n": "I love pink",
		"mod_ilp_d": "White blocks turn pink :3, red blocks turn purple >:3 and slimes turn sky blue",
		"mod_ily_n": "I love yellow",
		"mod_ily_d": "White blocks turn yellow, red blocks turn orange and slimes turn lime",
		"mod_ilg_n": "I love green",
		"mod_ilg_d": "White blocks turn dark green, red blocks turn light green and slimes turn teal",
		"mod_ilb_n": "I love blue",
		"mod_ilb_d": "White blocks turn very dark blue, red blocks turn dark sky blue and slimes turn violet",
		"mod_ils_n": "I LOVE SLIME",
		"mod_ils_d": "White blocks use the green slime model, red blocks and shots use red slime models",
		"mod_kkk_n": "The TRIPLE K",
		"mod_kkk_d": "White blocks turn black with a white K, red blocks turn white with a black K and slimes turn black",
		"kkk_msg": "GOLDEN DOOR! You unlocked the mod The TRIPLE K",
		"secrets_title": "SECRETS",
		"ach_kkk_n": "The TRIPLE K",
		"ach_kkk_d": "Find the door of The TRIPLE K",
		"ach_end_n": "End?",
		"ach_end_d": "Finish the Beta",
		"ach_gold_n": "Gold",
		"ach_gold_d": "Heart of gold!",
		"ach_modder_n": "Modder",
		"ach_modder_d": "Download a mod",
		"ach_hitbox_n": "Hitbox master",
		"ach_hitbox_d": "Clear levels 11-15 without taking damage",
		"ach_hitbox2_n": "Hitbox master II",
		"ach_hitbox2_d": "Clear levels 21-25 without taking damage",
		"ach_door_n": "Door",
		"ach_door_d": "Click the door in the menu",
		"ach_slime_n": "Slime killer",
		"ach_slime_d": "Kill the big slime in level 40",
		"pico_quedan": "Pickaxe: %d blocks left in this level",
		"ach_piedras_n": "Rock breaker",
		"ach_piedras_d": "Break 20 blocks (adds up across levels)",
		"ach_piedras_msg": "ACHIEVEMENT: Rock breaker",
		"tut_new": "One-use slime. Missed? Bump a wall back and forth 3 times",
		"multiplayer": "MULTIPLAYER",
		"nothing_here": "Nothing here yet",
		"mp_create": "CREATE ROOM",
		"mp_join": "JOIN ROOM",
		"mp_enter_code": "Type the room code",
		"mp_join_btn": "JOIN",
		"mp_connecting": "Connecting...",
		"mp_err_code": "Invalid code",
		"mp_err_conn": "Could not connect to the room",
		"mp_err_version": "The room uses another game version",
		"mp_err_full": "The room is full",
		"mp_err_started": "The race already started",
		"mp_err_banned": "You are banned from this room",
		"mp_err_noroom": "Room not found",
		"accessories": "ACCESSORIES",
		"acc_equip": "EQUIP",
		"acc_remove": "REMOVE",
		"ach_sticky_n": "Sticky situation",
		"ach_sticky_d": "Use 50 slimes in a row without failing (counts across levels)",
		"ach_sticky_msg": "ACHIEVEMENT: Sticky situation",
		"sticky_progress": "STICKY: %d/%d",
		"pvp_respawn": "RESPAWNING IN %d",
		"pvp_win": "WINNER: %s",
		"pvp_draw": "DRAW",
		"mp_need_n": "%d players are needed",
		"mp_fixed": "%d players",
		"bot_solo_sala": "Bots can only be added from a multiplayer room",
		"bot_no_ahora": "Bots can only be added or removed in the room, before starting",
		"bot_sala_llena": "The room is full",
		"bot_agregado": "%d bots added",
		"nube_ocupada": "That name is already saved in the cloud by another device: saving only on this device",
		"pvp_down": "DOWN! %d  (a teammate can revive you)",
		"pvp_revive_hint": "Hold F to revive",
		"pvp_reviving": "REVIVING...",
		"nube_conectando": "Connecting to your account...",
		"nube_t_crear": "CREATE A PASSWORD",
		"nube_sin_conexion": "No connection: try again in a moment",
		"no_session": "No session",
		"btn_login": "LOG IN",
		"btn_register": "REGISTER",
		"btn_logout": "LOG OUT",
		"nube_t_login": "LOG IN",
		"nube_s_login": "Enter your username and password to load your data.",
		"nube_t_registro": "REGISTER",
		"nube_s_registro": "Create a username and a password (write it twice). Each password opens its own data.",
		"nube_sin_usuario": "Write a username",
		"nube_mala_login": "Wrong username or password",
		"nube_existe": "That username already uses that password: log in or pick another password",
		"nube_reservado": "That username is reserved",
		"nube_t_nueva": "NEW ACCOUNT",
		"nube_s_nueva": "No account has that password. A new one will be created for this username: repeat the password to confirm.",
		"nube_s_crear": "It lets you recover your data if you reinstall the game. Write it down: it cannot be reset.",
		"nube_t_entrar": "ENTER YOUR PASSWORD",
		"nube_s_entrar": "Each password opens its own data. If this password is new for this username, you can create the account next.",
		"nube_pw": "Password",
		"nube_pw2": "Repeat the password",
		"nube_corta": "The password needs at least 4 characters",
		"nube_no_coincide": "The passwords do not match",
		"nube_mala": "Wrong password",
		"nube_demasiados": "Too many attempts. Try again in a few minutes",
		"nube_listo": "Account connected: your data is saved in the cloud",
		"nube_cancelar": "CANCEL",
		"nube_aceptar": "OK",
		"mod_pistolas_n": "Dual pistols",
		"mod_pistolas_d": "Two pistols at once: every shot fires two bullets",
		"mod_pistolas_lock": "Beat the Beta killing every slime without taking damage",
		"mod_mochila_n": "Backpack",
		"mod_mochila_d": "Press E to open it and see your items. You keep the lantern for good from the first lantern level, and every 20 levels you get a sandwich: 4 seconds of invincibility and +1 heart",
		"mod_mochila_lock": "Find the red door",
		"ach_mochila_n": "Backpack",
		"ach_mochila_d": "Find the red door",
		"mochila_found": "YOU FOUND THE BACKPACK!",
		"mochila_found_d": "New accessory unlocked: Backpack",
		"sandwich_got": "You got a sandwich! (E opens the backpack)",
		"sandwich_hud": "Sandwich x%d  (Q)",
		"sandwich_used": "Yum! 4 s of invincibility and +1 heart",
		"mochila_title": "BACKPACK",
		"mochila_vacia": "Empty",
		"mochila_linterna_n": "Lantern",
		"mochila_linterna_d": "You always have it in dark levels",
		"sandwich_n": "Sandwich",
		"sandwich_d": "4 seconds of invincibility and +1 heart",
		"sandwich_comer": "EAT",
		"mochila_cerrar": "CLOSE",
		"pistolas_ganadas": "NEW ACCESSORY: Dual pistols",
		"mod_minero_n": "Miner",
		"mod_minero_d": "A pickaxe next to your character: breaks blocks with 1 fewer hit. Normal levels: 3 blocks per level. Slime levels: unlimited",
		"mod_minero_lock": "Earn the Miner achievement to unlock this mod",
		"ach_minero_n": "Miner",
		"ach_minero_d": "Break 100 blocks in total",
		"ach_minero_msg": "ACHIEVEMENT: Miner  (MOD UNLOCKED)",
		"mp_cross": "Cross-play: PC and phone can play together",
		"mp_wake": "Connecting to the server... it can take up to 1 minute",
		"mp_kicked": "You were kicked from the room",
		"mp_banned_msg": "You were banned from the room",
		"mp_room_closed": "The room was closed",
		"mp_err_port": "Could not create the room (port in use)",
		"mp_room": "ROOM",
		"mp_code_net": "Internet",
		"mp_code_lan": "Same Wi-Fi",
		"mp_searching": "Looking for an internet connection...",
		"mp_no_net": "No network: no room code",
		"mp_copy": "COPY",
		"mp_players": "PLAYERS %d/%d",
		"mp_leader": "LEADER",
		"mp_you": "YOU",
		"mp_make_leader": "LEADER",
		"mp_kick": "KICK",
		"mp_ban": "BAN",
		"mp_mode": "MODE",
		"mp_soon": "soon",
		"mp_levels": "LEVELS",
		"mp_max": "MAX PLAYERS",
		"mp_start": "START",
		"mp_wait_leader": "Waiting for the leader...",
		"mp_need_players": "You need at least 2 players",
		"mp_go": "GO!",
		"mp_finished": "FINISHED!",
		"mp_spectating": "Spectating the others",
		"mp_end_race": "END RACE",
		"mp_results": "RESULTS",
		"mp_dnf": "did not finish",
		"mp_back_lobby": "BACK TO ROOM",
		"mp_leave": "LEAVE",
		"mp_pause_note": "The race keeps running",
		"pvp_pause_note": "The match keeps running: you are frozen and others can still hit you",
		"all_ach": "ALL ACHIEVEMENTS UNLOCKED",
		"which_device": "What are you playing on?",
		"phone": "PHONE",
		"load_save": "Load save file?",
		"saved_level": "Saved game: level %d",
		"yes": "YES",
		"no": "NO",
		"memorize": "MEMORIZE!  %.1f",
		"invincible": "INVINCIBLE: %.1f",
		"click": "CLICK",
		"gun_msg": "GUN!  %s = shoot",
		"dash_msg": "DASH!  %s = dash",
		"tut_slime": "Push into the SLIME: 1, 2 or 3 s = more power",
		"tut_fire": "Fire! Hold longer to fly over it",
		"tut_ghost": "Ghost blocks can only be crossed while you fly!",
		"dash_counter": "DASH to dodge bullets: dodged %d/%d",
		"dash_hit": "USE DASH TO DODGE!",
		"dash_done": "Tutorial complete! Go to the door.",
		"dash_first": "DODGE WITH DASH FIRST",
		"ach_slime_msg": "ACHIEVEMENT: Slime killer",
		"mod_unlocked": "MOD UNLOCKED: I LOVE SLIME",
		"boss_defeated": "BIG SLIME DEFEATED!",
		"kill_boss": "KILL THE BIG SLIME!",
		"gold_heart_ach": "GOLDEN HEART!  ACHIEVEMENT: Gold",
		"gold_heart": "GOLDEN HEART!",
		"lantern_found": "LANTERN FOUND!",
		"need_lantern": "YOU NEED THE LANTERN",
		"ach_hitbox_msg": "ACHIEVEMENT: Hitbox master",
		"ach_hitbox2_msg": "ACHIEVEMENT: Hitbox master II",
		"paused": "PAUSED",
		"resume": "RESUME",
		"pause_note": "Your progress is saved when you exit",
		"console": "CONSOLE",
		"console_hint": "Type a command...",
		"close": "CLOSE",
		"unknown_cmd": "Unknown command (type a level 1-%d)",
		"tp_msg": "TP: LEVEL %d",
		"end_title": "YOU FINISHED THE BETA!",
		"ach_unlocked": "ACHIEVEMENT UNLOCKED!",
		"menu": "MENU",
	},
	"es": {
		"level": "NIVEL",
		"warning": "CUIDADO",
		"big_slime": "SLIME GIGANTE",
		"username": "Nombre de usuario",
		"confirm_name": "Confirmar nombre (no se podrá cambiar después)",
		"language": "Idioma",
		"achievements": "LOGROS",
		"play": "JUGAR",
		"mods": "MODS",
		"exit_game": "SALIR",
		"back": "VOLVER",
		"unlock_door": "LOGRO DESBLOQUEADO: Puerta",
		"unlock_modder": "LOGRO DESBLOQUEADO: Modder",
		"name_unlocked": "NOMBRE DESBLOQUEADO: ya puedes cambiarlo",
		"mods_title": "MODS  %d/2",
		"achievements_title": "LOGROS  %d/3",
		"mod_locked_desc": "Mata al slime gigante para desbloquear este mod",
		"mod_locked_btn": "BLOQUEADO",
		"mod_active": "ACTIVO",
		"mod_use": "USAR",
		"mod_install": "INSTALAR",
		"mod_base_n": "Base",
		"mod_base_d": "El juego base, sin mods",
		"mod_ilp_n": "Me encanta el rosa",
		"mod_ilp_d": "Los bloques blancos se vuelven rosas :3, los rojos morados >:3 y los slimes celestes",
		"mod_ily_n": "Me encanta el amarillo",
		"mod_ily_d": "Los bloques blancos se vuelven amarillos, los rojos naranjas y los slimes lima",
		"mod_ilg_n": "Me encanta el verde",
		"mod_ilg_d": "Los bloques blancos se vuelven verde oscuro, los rojos verde claro y los slimes turquesa",
		"mod_ilb_n": "Me encanta el azul",
		"mod_ilb_d": "Los bloques blancos se vuelven azul muy oscuro, los rojos celeste oscuro y los slimes violeta",
		"mod_ils_n": "ME ENCANTA EL SLIME",
		"mod_ils_d": "Los bloques blancos usan el modelo de slime verde; los bloques rojos y los disparos usan modelos de slime rojo",
		"mod_kkk_n": "The TRIPLE K",
		"mod_kkk_d": "Los bloques blancos se vuelven negros con una K blanca, los rojos blancos con una K negra y los slimes negros",
		"kkk_msg": "¡PUERTA DORADA! Desbloqueaste el mod The TRIPLE K",
		"secrets_title": "SECRETOS",
		"ach_kkk_n": "The TRIPLE K",
		"ach_kkk_d": "Encuentra la puerta de la The TRIPLE K",
		"ach_end_n": "¿Fin?",
		"ach_end_d": "Termina la Beta",
		"ach_gold_n": "Oro",
		"ach_gold_d": "¡Corazón de oro!",
		"ach_modder_n": "Modder",
		"ach_modder_d": "Descarga un mod",
		"ach_hitbox_n": "Maestro de hitbox",
		"ach_hitbox_d": "Supera los niveles 11-15 sin recibir daño",
		"ach_hitbox2_n": "Maestro de hitbox II",
		"ach_hitbox2_d": "Supera los niveles 21-25 sin recibir daño",
		"ach_door_n": "Puerta",
		"ach_door_d": "Haz clic en la puerta del menú",
		"ach_slime_n": "Asesino de slimes",
		"ach_slime_d": "Mata al slime gigante en el nivel 40",
		"pico_quedan": "Pico: quedan %d bloques en este nivel",
		"ach_piedras_n": "Rompe piedras",
		"ach_piedras_d": "Rompe 20 bloques (se suma entre niveles)",
		"ach_piedras_msg": "LOGRO: Rompe piedras",
		"tut_new": "Slime de 1 uso. ¿Fallaste? Ve y vuelve contra una pared 3 veces",
		"multiplayer": "MULTIJUGADOR",
		"nothing_here": "Nada aquí aún",
		"mp_create": "CREAR SALA",
		"mp_join": "ENTRAR A SALA",
		"mp_enter_code": "Escribe el código de la sala",
		"mp_join_btn": "UNIRSE",
		"mp_connecting": "Conectando...",
		"mp_err_code": "Código no válido",
		"mp_err_conn": "No se pudo conectar a la sala",
		"mp_err_version": "La sala usa otra versión del juego",
		"mp_err_full": "La sala está llena",
		"mp_err_started": "La carrera ya empezó",
		"mp_err_banned": "Estás baneado de esta sala",
		"mp_err_noroom": "Sala no encontrada",
		"accessories": "ACCESORIOS",
		"acc_equip": "EQUIPAR",
		"acc_remove": "QUITAR",
		"ach_sticky_n": "Situación pegajosa",
		"ach_sticky_d": "Usa 50 slimes seguidos sin fallar (cuenta entre niveles)",
		"ach_sticky_msg": "LOGRO: Situación pegajosa",
		"sticky_progress": "PEGAJOSA: %d/%d",
		"pvp_respawn": "REAPARECES EN %d",
		"pvp_win": "GANA: %s",
		"pvp_draw": "EMPATE",
		"mp_need_n": "Hacen falta %d jugadores",
		"mp_fixed": "%d jugadores",
		"bot_solo_sala": "Solo puedes meter bots desde una sala multijugador",
		"bot_no_ahora": "Los bots solo se agregan o quitan en la sala, antes de empezar",
		"bot_sala_llena": "La sala está llena",
		"bot_agregado": "%d bots agregados",
		"nube_ocupada": "Ese nombre ya está guardado en la nube por otro dispositivo: se guardará solo en este dispositivo",
		"pvp_down": "¡DERRIBADO! %d  (un compañero puede reanimarte)",
		"pvp_revive_hint": "Mantén F para reanimar",
		"pvp_reviving": "REANIMANDO...",
		"nube_conectando": "Conectando con tu cuenta...",
		"nube_t_crear": "CREA UNA CONTRASEÑA",
		"nube_sin_conexion": "Sin conexión: prueba de nuevo en un momento",
		"no_session": "Sin sesión",
		"btn_login": "INICIAR SESIÓN",
		"btn_register": "REGISTRARSE",
		"btn_logout": "CERRAR SESIÓN",
		"nube_t_login": "INICIAR SESIÓN",
		"nube_s_login": "Escribe tu usuario y tu contraseña para cargar tus datos.",
		"nube_t_registro": "REGISTRARSE",
		"nube_s_registro": "Crea un usuario y una contraseña (escríbela dos veces). Cada contraseña abre sus propios datos.",
		"nube_sin_usuario": "Escribe un usuario",
		"nube_mala_login": "Usuario o contraseña incorrectos",
		"nube_existe": "Ese usuario ya usa esa contraseña: inicia sesión o elige otra contraseña",
		"nube_reservado": "Ese usuario está reservado",
		"nube_t_nueva": "CUENTA NUEVA",
		"nube_s_nueva": "No hay ninguna cuenta con esa contraseña. Se creará una nueva para este usuario: repítela para confirmar.",
		"nube_s_crear": "Sirve para recuperar tus datos si reinstalas el juego. Anótala: no se puede restablecer.",
		"nube_t_entrar": "INGRESA TU CONTRASEÑA",
		"nube_s_entrar": "Cada contraseña abre sus propios datos. Si es nueva para este usuario, después podrás crear la cuenta.",
		"nube_pw": "Contraseña",
		"nube_pw2": "Repite la contraseña",
		"nube_corta": "La contraseña necesita al menos 4 caracteres",
		"nube_no_coincide": "Las contraseñas no coinciden",
		"nube_mala": "Contraseña incorrecta",
		"nube_demasiados": "Demasiados intentos. Prueba otra vez en unos minutos",
		"nube_listo": "Cuenta conectada: tus datos se guardan en la nube",
		"nube_cancelar": "CANCELAR",
		"nube_aceptar": "ACEPTAR",
		"mod_pistolas_n": "Pistolas dobles",
		"mod_pistolas_d": "Dos pistolas a la vez: cada disparo lanza dos balas",
		"mod_pistolas_lock": "Pásate la Beta matando a todos los slimes sin recibir daño",
		"mod_mochila_n": "Mochila",
		"mod_mochila_d": "Pulsa E para abrirla y ver tus objetos. Guardas la linterna para siempre desde el primer nivel con linterna, y cada 20 niveles ganas un sándwich: 4 segundos de invencibilidad y +1 corazón",
		"mod_mochila_lock": "Encuentra la puerta roja",
		"ach_mochila_n": "Mochila",
		"ach_mochila_d": "Encuentra la puerta roja",
		"mochila_found": "¡ENCONTRASTE LA MOCHILA!",
		"mochila_found_d": "Nuevo accesorio desbloqueado: Mochila",
		"sandwich_got": "¡Ganaste un sándwich! (E abre la mochila)",
		"sandwich_hud": "Sándwich x%d  (Q)",
		"sandwich_used": "¡Rico! 4 s de invencibilidad y +1 corazón",
		"mochila_title": "MOCHILA",
		"mochila_vacia": "Vacía",
		"mochila_linterna_n": "Linterna",
		"mochila_linterna_d": "La tienes siempre en los niveles oscuros",
		"sandwich_n": "Sándwich",
		"sandwich_d": "4 segundos de invencibilidad y +1 corazón",
		"sandwich_comer": "COMER",
		"mochila_cerrar": "CERRAR",
		"pistolas_ganadas": "NUEVO ACCESORIO: Pistolas dobles",
		"mod_minero_n": "Minero",
		"mod_minero_d": "Un pico al lado de tu personaje: rompes bloques con 1 golpe menos. Niveles normales: 3 bloques por nivel. Niveles con slimes: infinitos",
		"mod_minero_lock": "Consigue el logro Minero para desbloquear este mod",
		"ach_minero_n": "Minero",
		"ach_minero_d": "Rompe 100 bloques en total",
		"ach_minero_msg": "LOGRO: Minero  (MOD DESBLOQUEADO)",
		"mp_cross": "Juego cruzado: PC y teléfono pueden jugar juntos",
		"mp_wake": "Conectando con el servidor... puede tardar hasta 1 minuto",
		"mp_kicked": "Te expulsaron de la sala",
		"mp_banned_msg": "Te banearon de la sala",
		"mp_room_closed": "La sala se cerró",
		"mp_err_port": "No se pudo crear la sala (puerto ocupado)",
		"mp_room": "SALA",
		"mp_code_net": "Internet",
		"mp_code_lan": "Mismo Wi-Fi",
		"mp_searching": "Buscando conexión de internet...",
		"mp_no_net": "Sin red: no hay código de sala",
		"mp_copy": "COPIAR",
		"mp_players": "JUGADORES %d/%d",
		"mp_leader": "LÍDER",
		"mp_you": "TÚ",
		"mp_make_leader": "LÍDER",
		"mp_kick": "EXPULSAR",
		"mp_ban": "BANEAR",
		"mp_mode": "MODO",
		"mp_soon": "pronto",
		"mp_levels": "NIVELES",
		"mp_max": "MÁX. JUGADORES",
		"mp_start": "INICIAR",
		"mp_wait_leader": "Esperando al líder...",
		"mp_need_players": "Hacen falta al menos 2 jugadores",
		"mp_go": "¡YA!",
		"mp_finished": "¡TERMINASTE!",
		"mp_spectating": "Mirando a los demás",
		"mp_end_race": "TERMINAR CARRERA",
		"mp_results": "RESULTADOS",
		"mp_dnf": "no terminó",
		"mp_back_lobby": "VOLVER A LA SALA",
		"mp_leave": "SALIR",
		"mp_pause_note": "La carrera sigue corriendo",
		"pvp_pause_note": "La partida sigue: tú quedas quieto y los demás todavía te pueden disparar",
		"all_ach": "TODOS LOS LOGROS DESBLOQUEADOS",
		"which_device": "¿En qué juegas?",
		"phone": "TELÉFONO",
		"load_save": "¿Cargar partida guardada?",
		"saved_level": "Partida guardada: nivel %d",
		"yes": "SÍ",
		"no": "NO",
		"memorize": "¡MEMORIZA!  %.1f",
		"invincible": "INVENCIBLE: %.1f",
		"click": "CLIC",
		"gun_msg": "¡PISTOLA!  %s = disparar",
		"dash_msg": "¡DASH!  %s = dash",
		"tut_slime": "Empuja contra el SLIME: 1, 2 o 3 s = más fuerza",
		"tut_fire": "¡Fuego! Mantén más tiempo para volar sobre él",
		"tut_ghost": "¡Los bloques fantasma solo se cruzan mientras vuelas!",
		"dash_counter": "DASH para esquivar balas: esquivadas %d/%d",
		"dash_hit": "¡USA DASH PARA ESQUIVAR!",
		"dash_done": "¡Tutorial completado! Ve a la puerta.",
		"dash_first": "PRIMERO ESQUIVA CON DASH",
		"ach_slime_msg": "LOGRO: Asesino de slimes",
		"mod_unlocked": "MOD DESBLOQUEADO: ME ENCANTA EL SLIME",
		"boss_defeated": "¡SLIME GIGANTE DERROTADO!",
		"kill_boss": "¡MATA AL SLIME GIGANTE!",
		"gold_heart_ach": "¡CORAZÓN DORADO!  LOGRO: Oro",
		"gold_heart": "¡CORAZÓN DORADO!",
		"lantern_found": "¡LINTERNA ENCONTRADA!",
		"need_lantern": "NECESITAS LA LINTERNA",
		"ach_hitbox_msg": "LOGRO: Maestro de hitbox",
		"ach_hitbox2_msg": "LOGRO: Maestro de hitbox II",
		"paused": "PAUSA",
		"resume": "SEGUIR",
		"pause_note": "Tu progreso se guarda al salir",
		"console": "CONSOLA",
		"console_hint": "Escribe un comando...",
		"close": "CERRAR",
		"unknown_cmd": "Comando desconocido (escribe un nivel 1-%d)",
		"tp_msg": "TP: NIVEL %d",
		"end_title": "¡TERMINASTE LA BETA!",
		"ach_unlocked": "¡LOGRO DESBLOQUEADO!",
		"menu": "MENÚ",
	},
	"ru": {
		"level": "УРОВЕНЬ",
		"warning": "ВНИМАНИЕ",
		"big_slime": "БОЛЬШОЙ СЛАЙМ",
		"username": "Имя пользователя",
		"confirm_name": "Подтвердить имя (потом изменить нельзя)",
		"language": "Язык",
		"achievements": "ДОСТИЖЕНИЯ",
		"play": "ИГРАТЬ",
		"mods": "МОДЫ",
		"exit_game": "ВЫХОД",
		"back": "НАЗАД",
		"unlock_door": "ДОСТИЖЕНИЕ ПОЛУЧЕНО: Дверь",
		"unlock_modder": "ДОСТИЖЕНИЕ ПОЛУЧЕНО: Моддер",
		"name_unlocked": "ИМЯ РАЗБЛОКИРОВАНО: теперь его можно изменить",
		"mods_title": "МОДЫ  %d/2",
		"achievements_title": "ДОСТИЖЕНИЯ  %d/3",
		"mod_locked_desc": "Убей большого слайма, чтобы разблокировать этот мод",
		"mod_locked_btn": "ЗАКРЫТО",
		"mod_active": "АКТИВЕН",
		"mod_use": "ВЫБРАТЬ",
		"mod_install": "УСТАНОВИТЬ",
		"mod_base_n": "Базовая",
		"mod_base_d": "Базовая игра без модов",
		"mod_ilp_n": "Люблю розовый",
		"mod_ilp_d": "Белые блоки становятся розовыми :3, красные — фиолетовыми >:3, а слаймы — голубыми",
		"mod_ily_n": "Люблю жёлтый",
		"mod_ily_d": "Белые блоки становятся жёлтыми, красные — оранжевыми, а слаймы — лаймовыми",
		"mod_ilg_n": "Люблю зелёный",
		"mod_ilg_d": "Белые блоки становятся тёмно-зелёными, красные — светло-зелёными, а слаймы — бирюзовыми",
		"mod_ilb_n": "Люблю синий",
		"mod_ilb_d": "Белые блоки становятся очень тёмно-синими, красные — тёмно-голубыми, а слаймы — фиолетовыми",
		"mod_ils_n": "ЛЮБЛЮ СЛАЙМОВ",
		"mod_ils_d": "Белые блоки используют модель зелёного слайма, красные блоки и выстрелы — модели красного слайма",
		"mod_kkk_n": "The TRIPLE K",
		"mod_kkk_d": "Белые блоки становятся чёрными с белой K, красные — белыми с чёрной K, а слаймы — чёрными",
		"kkk_msg": "ЗОЛОТАЯ ДВЕРЬ! Вы открыли мод The TRIPLE K",
		"secrets_title": "СЕКРЕТЫ",
		"ach_kkk_n": "The TRIPLE K",
		"ach_kkk_d": "Найдите дверь The TRIPLE K",
		"ach_end_n": "Конец?",
		"ach_end_d": "Пройди Бету",
		"ach_gold_n": "Золото",
		"ach_gold_d": "Золотое сердце!",
		"ach_modder_n": "Моддер",
		"ach_modder_d": "Скачай мод",
		"ach_hitbox_n": "Мастер хитбоксов",
		"ach_hitbox_d": "Пройди уровни 11-15, не получив урона",
		"ach_hitbox2_n": "Мастер хитбоксов II",
		"ach_hitbox2_d": "Пройди уровни 21-25, не получив урона",
		"ach_door_n": "Дверь",
		"ach_door_d": "Нажми на дверь в меню",
		"ach_slime_n": "Убийца слаймов",
		"ach_slime_d": "Убей большого слайма на уровне 40",
		"pico_quedan": "Кирка: осталось блоков на уровне: %d",
		"ach_piedras_n": "Крушитель камней",
		"ach_piedras_d": "Разрушь 20 блоков (суммируется по уровням)",
		"ach_piedras_msg": "ДОСТИЖЕНИЕ: Крушитель камней",
		"tut_new": "Слайм одноразовый. Промах? Ударься о стену 3 раза туда-сюда",
		"multiplayer": "МУЛЬТИПЛЕЕР",
		"nothing_here": "Здесь пока ничего нет",
		"mp_create": "СОЗДАТЬ КОМНАТУ",
		"mp_join": "ВОЙТИ В КОМНАТУ",
		"mp_enter_code": "Введите код комнаты",
		"mp_join_btn": "ВОЙТИ",
		"mp_connecting": "Подключение...",
		"mp_err_code": "Неверный код",
		"mp_err_conn": "Не удалось подключиться к комнате",
		"mp_err_version": "В комнате другая версия игры",
		"mp_err_full": "Комната заполнена",
		"mp_err_started": "Гонка уже началась",
		"mp_err_banned": "Вы забанены в этой комнате",
		"mp_err_noroom": "Комната не найдена",
		"accessories": "АКСЕССУАРЫ",
		"acc_equip": "НАДЕТЬ",
		"acc_remove": "СНЯТЬ",
		"ach_sticky_n": "Липкая ситуация",
		"ach_sticky_d": "Используй 50 слаймов подряд без ошибок (считается между уровнями)",
		"ach_sticky_msg": "ДОСТИЖЕНИЕ: Липкая ситуация",
		"sticky_progress": "ЛИПКАЯ: %d/%d",
		"pvp_respawn": "ВОЗРОЖДЕНИЕ ЧЕРЕЗ %d",
		"pvp_win": "ПОБЕДА: %s",
		"pvp_draw": "НИЧЬЯ",
		"mp_need_n": "Нужно игроков: %d",
		"mp_fixed": "Игроков: %d",
		"bot_solo_sala": "Ботов можно добавлять только в комнате мультиплеера",
		"bot_no_ahora": "Ботов можно добавлять или убирать только в комнате до начала игры",
		"bot_sala_llena": "Комната заполнена",
		"bot_agregado": "Ботов добавлено: %d",
		"nube_ocupada": "Это имя уже сохранено в облаке другим устройством: сохранение только на этом устройстве",
		"pvp_down": "СБИТ! %d  (напарник может поднять вас)",
		"pvp_revive_hint": "Удерживайте F, чтобы поднять",
		"pvp_reviving": "ПОДНИМАЕМ...",
		"nube_conectando": "Подключение к аккаунту...",
		"nube_t_crear": "СОЗДАЙТЕ ПАРОЛЬ",
		"nube_sin_conexion": "Нет соединения: попробуйте ещё раз",
		"no_session": "Нет сессии",
		"btn_login": "ВОЙТИ",
		"btn_register": "РЕГИСТРАЦИЯ",
		"btn_logout": "ВЫЙТИ",
		"nube_t_login": "ВХОД",
		"nube_s_login": "Введите имя и пароль, чтобы загрузить данные.",
		"nube_t_registro": "РЕГИСТРАЦИЯ",
		"nube_s_registro": "Создайте имя и пароль (введите его дважды). Каждый пароль открывает свои данные.",
		"nube_sin_usuario": "Введите имя",
		"nube_mala_login": "Неверное имя или пароль",
		"nube_existe": "У этого имени уже есть такой пароль: войдите или выберите другой",
		"nube_reservado": "Это имя зарезервировано",
		"nube_t_nueva": "НОВЫЙ АККАУНТ",
		"nube_s_nueva": "Аккаунта с таким паролем нет. Будет создан новый: повторите пароль для подтверждения.",
		"nube_s_crear": "Он нужен, чтобы вернуть данные после переустановки. Запишите его: сбросить нельзя.",
		"nube_t_entrar": "ВВЕДИТЕ ПАРОЛЬ",
		"nube_s_entrar": "Каждый пароль открывает свои данные. Если пароль новый, можно будет создать аккаунт.",
		"nube_pw": "Пароль",
		"nube_pw2": "Повторите пароль",
		"nube_corta": "Пароль должен быть не короче 4 символов",
		"nube_no_coincide": "Пароли не совпадают",
		"nube_mala": "Неверный пароль",
		"nube_demasiados": "Слишком много попыток. Попробуйте через несколько минут",
		"nube_listo": "Аккаунт подключён: данные сохраняются в облаке",
		"nube_cancelar": "ОТМЕНА",
		"nube_aceptar": "ОК",
		"mod_pistolas_n": "Двойные пистолеты",
		"mod_pistolas_d": "Два пистолета сразу: каждый выстрел — две пули",
		"mod_pistolas_lock": "Пройди бету, убив всех слаймов и не получив урона",
		"mod_mochila_n": "Рюкзак",
		"mod_mochila_d": "Нажмите E, чтобы открыть и увидеть предметы. Фонарь остаётся у вас навсегда с первого уровня с фонарём, а каждые 20 уровней вы получаете бутерброд: 4 секунды неуязвимости и +1 сердце",
		"mod_mochila_lock": "Найди красную дверь",
		"ach_mochila_n": "Рюкзак",
		"ach_mochila_d": "Найди красную дверь",
		"mochila_found": "ВЫ НАШЛИ РЮКЗАК!",
		"mochila_found_d": "Новый аксессуар: Рюкзак",
		"sandwich_got": "Вы получили бутерброд! (E — открыть рюкзак)",
		"sandwich_hud": "Бутерброд x%d  (Q)",
		"sandwich_used": "Вкусно! 4 с неуязвимости и +1 сердце",
		"mochila_title": "РЮКЗАК",
		"mochila_vacia": "Пусто",
		"mochila_linterna_n": "Фонарь",
		"mochila_linterna_d": "Всегда с вами на тёмных уровнях",
		"sandwich_n": "Бутерброд",
		"sandwich_d": "4 секунды неуязвимости и +1 сердце",
		"sandwich_comer": "СЪЕСТЬ",
		"mochila_cerrar": "ЗАКРЫТЬ",
		"pistolas_ganadas": "НОВЫЙ АКСЕССУАР: Двойные пистолеты",
		"mod_minero_n": "Шахтёр",
		"mod_minero_d": "Кирка рядом с персонажем: блоки ломаются на 1 удар быстрее. Обычные уровни: 3 блока за уровень. Уровни со слаймами: без лимита",
		"mod_minero_lock": "Получи достижение «Шахтёр», чтобы открыть этот мод",
		"ach_minero_n": "Шахтёр",
		"ach_minero_d": "Разрушь 100 блоков суммарно",
		"ach_minero_msg": "ДОСТИЖЕНИЕ: Шахтёр  (МОД ОТКРЫТ)",
		"mp_cross": "Кросс-плей: ПК и телефон могут играть вместе",
		"mp_wake": "Подключение к серверу... может занять до минуты",
		"mp_kicked": "Вас выгнали из комнаты",
		"mp_banned_msg": "Вас забанили в комнате",
		"mp_room_closed": "Комната закрыта",
		"mp_err_port": "Не удалось создать комнату (порт занят)",
		"mp_room": "КОМНАТА",
		"mp_code_net": "Интернет",
		"mp_code_lan": "Тот же Wi-Fi",
		"mp_searching": "Поиск подключения к интернету...",
		"mp_no_net": "Нет сети: кода комнаты нет",
		"mp_copy": "КОПИЯ",
		"mp_players": "ИГРОКИ %d/%d",
		"mp_leader": "ЛИДЕР",
		"mp_you": "ТЫ",
		"mp_make_leader": "ЛИДЕР",
		"mp_kick": "ВЫГНАТЬ",
		"mp_ban": "БАН",
		"mp_mode": "РЕЖИМ",
		"mp_soon": "скоро",
		"mp_levels": "УРОВНИ",
		"mp_max": "МАКС. ИГРОКОВ",
		"mp_start": "СТАРТ",
		"mp_wait_leader": "Ожидание лидера...",
		"mp_need_players": "Нужно минимум 2 игрока",
		"mp_go": "ВПЕРЁД!",
		"mp_finished": "ФИНИШ!",
		"mp_spectating": "Наблюдаешь за остальными",
		"mp_end_race": "ЗАКОНЧИТЬ ГОНКУ",
		"mp_results": "РЕЗУЛЬТАТЫ",
		"mp_dnf": "не финишировал",
		"mp_back_lobby": "НАЗАД В КОМНАТУ",
		"mp_leave": "ВЫЙТИ",
		"mp_pause_note": "Гонка продолжается",
		"pvp_pause_note": "Матч продолжается: ты стоишь на месте, и по тебе могут стрелять",
		"all_ach": "ВСЕ ДОСТИЖЕНИЯ ПОЛУЧЕНЫ",
		"which_device": "На чём играешь?",
		"phone": "ТЕЛЕФОН",
		"load_save": "Загрузить сохранение?",
		"saved_level": "Сохранение: уровень %d",
		"yes": "ДА",
		"no": "НЕТ",
		"memorize": "ЗАПОМНИ!  %.1f",
		"invincible": "НЕУЯЗВИМОСТЬ: %.1f",
		"click": "КЛИК",
		"gun_msg": "ПИСТОЛЕТ!  %s = стрелять",
		"dash_msg": "РЫВОК!  %s = рывок",
		"tut_slime": "Толкай СЛАЙМА: 1, 2 или 3 с = больше силы",
		"tut_fire": "Огонь! Держи дольше, чтобы перелететь",
		"tut_ghost": "Призрачные блоки проходятся только в полёте!",
		"dash_counter": "РЫВОК против пуль: уклонений %d/%d",
		"dash_hit": "ИСПОЛЬЗУЙ РЫВОК, ЧТОБЫ УКЛОНИТЬСЯ!",
		"dash_done": "Обучение пройдено! Иди к двери.",
		"dash_first": "СНАЧАЛА УКЛОНИСЬ РЫВКОМ",
		"ach_slime_msg": "ДОСТИЖЕНИЕ: Убийца слаймов",
		"mod_unlocked": "МОД РАЗБЛОКИРОВАН: ЛЮБЛЮ СЛАЙМОВ",
		"boss_defeated": "БОЛЬШОЙ СЛАЙМ ПОБЕЖДЁН!",
		"kill_boss": "УБЕЙ БОЛЬШОГО СЛАЙМА!",
		"gold_heart_ach": "ЗОЛОТОЕ СЕРДЦЕ!  ДОСТИЖЕНИЕ: Золото",
		"gold_heart": "ЗОЛОТОЕ СЕРДЦЕ!",
		"lantern_found": "ФОНАРЬ НАЙДЕН!",
		"need_lantern": "НУЖЕН ФОНАРЬ",
		"ach_hitbox_msg": "ДОСТИЖЕНИЕ: Мастер хитбоксов",
		"ach_hitbox2_msg": "ДОСТИЖЕНИЕ: Мастер хитбоксов II",
		"paused": "ПАУЗА",
		"resume": "ПРОДОЛЖИТЬ",
		"pause_note": "Прогресс сохраняется при выходе",
		"console": "КОНСОЛЬ",
		"console_hint": "Введи команду...",
		"close": "ЗАКРЫТЬ",
		"unknown_cmd": "Неизвестная команда (введи уровень 1-%d)",
		"tp_msg": "ТП: УРОВЕНЬ %d",
		"end_title": "ТЫ ПРОШЁЛ БЕТУ!",
		"ach_unlocked": "ДОСТИЖЕНИЕ ПОЛУЧЕНО!",
		"menu": "МЕНЮ",
	},
}


# Devuelve el texto de la clave en el idioma actual (si falta, usa inglés; si tampoco, la propia clave)
func t(clave: String) -> String:
	var tabla = TEXTOS.get(idioma, TEXTOS["en"])
	if tabla.has(clave):
		return tabla[clave]
	return TEXTOS["en"].get(clave, clave)


# true en los niveles con oscuridad y linterna: 16 a 25 y los nuevos (41 en adelante)
func nivel_es_oscuro() -> bool:
	return (nivel_actual >= nivel_oscuridad and nivel_actual < nivel_slime) or nivel_actual >= nivel_slime2


# true solo en los niveles 21 a 25 (al tomar la linterna se ve el mapa unos segundos)
func en_nivel_memoria() -> bool:
	return nivel_actual >= nivel_memoria and nivel_actual < nivel_slime


# Botón con un globo de texto (arriba a la derecha). Al pulsarlo se despliegan los idiomas.
func crear_selector_idioma():
	boton_idioma = Button.new()
	boton_idioma.custom_minimum_size = Vector2(64, 50)
	boton_idioma.position = Vector2(1152 - 84, 20)
	boton_idioma.tooltip_text = t("language")

	# El globo: un cuadro con esquinas cortadas y una colita abajo a la izquierda
	var globo = Polygon2D.new()
	globo.polygon = PackedVector2Array([
		Vector2(14, 8), Vector2(50, 8), Vector2(54, 12), Vector2(54, 28), Vector2(50, 32),
		Vector2(30, 32), Vector2(20, 42), Vector2(21, 32), Vector2(14, 32), Vector2(10, 28), Vector2(10, 12)])
	globo.color = Color(1, 1, 1)
	boton_idioma.add_child(globo)
	# Los tres puntitos del globo
	for i in range(3):
		var punto = ColorRect.new()
		punto.color = Color(0, 0.6, 1)
		punto.size = Vector2(6, 6)
		punto.position = Vector2(19 + i * 11, 17)
		punto.mouse_filter = Control.MOUSE_FILTER_IGNORE
		boton_idioma.add_child(punto)
	boton_idioma.pressed.connect(_on_idioma_pulsado)
	menu_capa.add_child(boton_idioma)

	# Lista de idiomas, debajo del globo
	panel_idioma = PanelContainer.new()
	panel_idioma.position = Vector2(1152 - 224, 76)
	panel_idioma.visible = false
	var caja = VBoxContainer.new()
	caja.add_theme_constant_override("separation", 6)
	panel_idioma.add_child(caja)
	for codigo in IDIOMAS:
		var boton = Button.new()
		boton.text = NOMBRES_IDIOMA[codigo]
		boton.custom_minimum_size = Vector2(200, 50)
		boton.add_theme_font_size_override("font_size", 26)
		boton.pressed.connect(_elegir_idioma.bind(codigo))
		caja.add_child(boton)
		botones_idioma[codigo] = boton
	menu_capa.add_child(panel_idioma)


func _on_idioma_pulsado():
	panel_idioma.visible = not panel_idioma.visible
	# El idioma que ya está puesto aparece apagado
	for codigo in botones_idioma:
		botones_idioma[codigo].disabled = codigo == idioma


func _elegir_idioma(codigo: String):
	idioma = codigo
	guardar_logros()
	panel_idioma.visible = false
	boton_idioma.tooltip_text = t("language")
	mostrar_pantalla_principal()  # se vuelve a dibujar el menú con el nuevo idioma


func _ready():
	randomize()
	mp_cargar_estado()
	agregar_teclas_wasd()
	cargar_logros()

	# Pantalla adaptable: el juego (1152 x 640) se escala a PC y teléfonos
	var ventana = get_window()
	ventana.content_scale_size = Vector2i(columnas * tamaño_bloque, filas * tamaño_bloque)
	ventana.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	ventana.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	# En teléfonos: pantalla horizontal (en PC no hace nada)
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)

	# Filtro de oscuridad (blanco = sin efecto; negro = todo oscuro)
	oscuridad = CanvasModulate.new()
	oscuridad.color = Color(1, 1, 1)
	add_child(oscuridad)

	capa_interfaz = CanvasLayer.new()
	add_child(capa_interfaz)

	texto_nivel = Label.new()
	texto_nivel.text = t("level") + ": " + str(nivel_actual)
	texto_nivel.position = Vector2(25, 25)
	texto_nivel.scale = Vector2(2, 2)
	texto_nivel.modulate = Color(0, 0.6, 1)
	capa_interfaz.add_child(texto_nivel)

	# Contador de invencibilidad (arriba, al centro)
	texto_invencible = Label.new()
	texto_invencible.position = Vector2(430, 25)
	texto_invencible.scale = Vector2(2, 2)
	texto_invencible.modulate = Color(1, 0.9, 0.2)
	texto_invencible.visible = false
	capa_interfaz.add_child(texto_invencible)

	texto_sandwich = Label.new()
	texto_sandwich.position = Vector2(25, 70)
	texto_sandwich.scale = Vector2(1.5, 1.5)
	texto_sandwich.modulate = Color(1, 0.8, 0.4)
	texto_sandwich.visible = false
	capa_interfaz.add_child(texto_sandwich)

	# Cartel de advertencia (nivel 10) y mensajes cortos
	texto_warning = Label.new()
	texto_warning.text = t("warning")
	texto_warning.position = Vector2(480, 25)
	texto_warning.scale = Vector2(2.5, 2.5)
	texto_warning.modulate = Color(1, 0.8, 0)
	texto_warning.visible = false
	capa_interfaz.add_child(texto_warning)

	# Cuenta regresiva para memorizar el mapa (niveles 21 a 25)
	texto_memoria = Label.new()
	texto_memoria.position = Vector2(380, 85)
	texto_memoria.scale = Vector2(2.5, 2.5)
	texto_memoria.modulate = Color(1, 0.9, 0.2)
	texto_memoria.visible = false
	capa_interfaz.add_child(texto_memoria)

	# Aviso fijo mientras el modo debug está activo (abajo a la izquierda)
	texto_debug = Label.new()
	texto_debug.text = "DEBUG"
	texto_debug.position = Vector2(25, 520)  # arriba de los botones F y D
	texto_debug.scale = Vector2(1.5, 1.5)
	texto_debug.modulate = Color(0.3, 1, 0.3)
	texto_debug.visible = false
	capa_interfaz.add_child(texto_debug)

	# Contador del slime (sigue al personaje) y texto del mini tutorial
	texto_slime = Label.new()
	texto_slime.scale = Vector2(2.5, 2.5)
	texto_slime.modulate = Color(0.4, 1, 0.4)
	texto_slime.visible = false
	capa_interfaz.add_child(texto_slime)

	texto_tutorial = Label.new()
	texto_tutorial.position = Vector2(200, 85)
	texto_tutorial.scale = Vector2(1.6, 1.6)
	texto_tutorial.modulate = Color(1, 1, 0.5)
	texto_tutorial.visible = false
	capa_interfaz.add_child(texto_tutorial)

	# Barra de vida del slime gigante (nivel 40)
	jefe_barra_fondo = ColorRect.new()
	jefe_barra_fondo.color = Color(1, 1, 1, 1)
	jefe_barra_fondo.position = Vector2(326, 70)
	jefe_barra_fondo.size = Vector2(500, 24)
	jefe_barra_fondo.visible = false
	capa_interfaz.add_child(jefe_barra_fondo)
	jefe_barra = ColorRect.new()
	jefe_barra.position = Vector2(329, 73)
	jefe_barra.size = Vector2(494, 18)
	jefe_barra.color = Color(0.3, 0.9, 0.3)
	jefe_barra.visible = false
	capa_interfaz.add_child(jefe_barra)
	jefe_nombre = Label.new()
	jefe_nombre.text = t("big_slime")
	jefe_nombre.position = Vector2(326, 96)
	jefe_nombre.modulate = Color(0.8, 1, 0.8)
	jefe_nombre.visible = false
	capa_interfaz.add_child(jefe_nombre)

	crear_boton_pausa()
	crear_botones_accion()
	crear_controles_tactiles()
	crear_corazones_interfaz()
	crear_puerta_meta()
	generar_mapa_procedural()

	# Título de la ventana en PC y menú principal
	get_window().title = "The Blue Door"
	crear_menu_principal()
	mp_preparar()


# En PC el personaje se mueve con las flechas o con WASD
func agregar_teclas_wasd():
	var teclas = {"ui_up": KEY_W, "ui_down": KEY_S, "ui_left": KEY_A, "ui_right": KEY_D}
	for accion in teclas:
		var evento = InputEventKey.new()
		evento.physical_keycode = teclas[accion]
		if not InputMap.action_has_event(accion, evento):
			InputMap.action_add_event(accion, evento)


# ==========================================
# CONTROLES TÁCTILES (flechas en pantalla para teléfonos)
# ==========================================
# El teclado (flechas) sigue funcionando en PC.
func crear_controles_tactiles():
	var centro = Vector2(1017, 505)  # abajo a la derecha
	var separacion = 75
	crear_boton_tactil("ui_up", centro + Vector2(0, -separacion), 0)
	crear_boton_tactil("ui_down", centro + Vector2(0, separacion), 180)
	crear_boton_tactil("ui_left", centro + Vector2(-separacion, 0), -90)
	crear_boton_tactil("ui_right", centro + Vector2(separacion, 0), 90)


func crear_boton_tactil(accion: String, pos: Vector2, rotacion: float):
	var lado = 70
	var boton = TouchScreenButton.new()
	boton.position = pos
	boton.action = accion
	boton.passby_press = true  # permite deslizar el dedo de un botón a otro
	if botones_solo_en_movil:
		boton.visibility_mode = TouchScreenButton.VISIBILITY_TOUCHSCREEN_ONLY

	var forma = RectangleShape2D.new()
	forma.size = Vector2(lado, lado)
	boton.shape = forma

	var fondo = ColorRect.new()
	fondo.size = Vector2(lado, lado)
	fondo.position = Vector2(-lado / 2, -lado / 2)
	fondo.color = Color(0, 0, 0, 0.9)  # fondo negro
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var flecha = Polygon2D.new()
	flecha.polygon = PackedVector2Array([Vector2(0, -20), Vector2(20, 12), Vector2(-20, 12)])
	flecha.rotation_degrees = rotacion
	flecha.color = Color(1, 1, 1, 0.9)

	boton.add_child(fondo)
	boton.add_child(flecha)

	# Se ilumina al presionarlo
	boton.pressed.connect(func():
		fondo.color = Color(0.3, 0.3, 0.3, 0.95)
		if accion == "ui_up":
			registrar_toque_arriba()
	)
	boton.released.connect(func():
		fondo.color = Color(0, 0, 0, 0.9)
	)

	boton.add_to_group("botones_tactiles")
	capa_interfaz.add_child(boton)


# ==========================================
# MENÚ PRINCIPAL
# ==========================================
# El juego queda en pausa detrás del menú hasta que se pulsa JUGAR.
func crear_menu_principal():
	get_tree().paused = true

	menu_capa = CanvasLayer.new()
	menu_capa.layer = 100  # por encima de todo lo demás
	menu_capa.process_mode = Node.PROCESS_MODE_ALWAYS  # sigue funcionando en pausa
	add_child(menu_capa)

	# Fondo negro que cubre toda la pantalla
	var fondo = ColorRect.new()
	fondo.color = Color(0, 0, 0, 1)
	menu_capa.add_child(fondo)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Ambiente visual animado del menú (efecto decorativo, independiente del juego).
	var ambiente = MenuAmbientFX.new()
	ambiente.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_capa.add_child(ambiente)

	var centro = CenterContainer.new()
	menu_capa.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var caja = VBoxContainer.new()
	menu_caja = caja
	caja.alignment = BoxContainer.ALIGNMENT_CENTER
	caja.add_theme_constant_override("separation", 20)
	centro.add_child(caja)

	# Nombre de usuario: arriba a la izquierda, máximo 10 letras
	campo_nombre = LineEdit.new()
	campo_nombre.placeholder_text = t("username")
	campo_nombre.max_length = 10
	campo_nombre.text = nombre_usuario
	campo_nombre.position = Vector2(20, 20)
	campo_nombre.custom_minimum_size = Vector2(240, 50)
	campo_nombre.add_theme_font_size_override("font_size", 26)
	campo_nombre.editable = false  # el nombre solo cambia iniciando sesión o registrándose
	campo_nombre.focus_mode = Control.FOCUS_NONE
	menu_capa.add_child(campo_nombre)

	# Iniciar sesión / Registrarse (sin sesión) o Cerrar sesión (con sesión), a la derecha del nombre
	boton_login = crear_boton_en(menu_capa, t("btn_login"), 200, 50, 20)
	boton_login.position = Vector2(270, 20)
	boton_login.pressed.connect(_on_login_pulsado)
	boton_registro = crear_boton_en(menu_capa, t("btn_register"), 170, 50, 20)
	boton_registro.position = Vector2(480, 20)
	boton_registro.pressed.connect(_on_registro_pulsado)
	boton_cerrar = crear_boton_en(menu_capa, t("btn_logout"), 210, 50, 20)
	boton_cerrar.position = Vector2(270, 20)
	boton_cerrar.pressed.connect(_on_cerrar_sesion_pulsado)

	# Check verde: aparece cuando hay un nombre escrito. Al pulsarlo el nombre queda fijo.
	boton_check = Button.new()
	boton_check.custom_minimum_size = Vector2(50, 50)
	boton_check.position = Vector2(270, 20)
	boton_check.tooltip_text = t("confirm_name")
	var marca = Line2D.new()
	marca.points = PackedVector2Array([Vector2(12, 27), Vector2(21, 37), Vector2(39, 14)])
	marca.width = 6
	marca.default_color = Color(0.2, 0.9, 0.3)
	boton_check.add_child(marca)
	menu_capa.add_child(boton_check)

	crear_selector_idioma()
	mostrar_pantalla_principal()
	if Engine.has_meta("kkk_secreto"):
		Engine.remove_meta("kkk_secreto")
		mostrar_pantalla_kkk()
	elif Engine.has_meta("mochila_secreto"):
		Engine.remove_meta("mochila_secreto")
		mostrar_pantalla_mochila()


# Muestra el nombre y los botones de sesión según haya sesión iniciada o no
func actualizar_check():
	boton_check.visible = false
	var en_menu = campo_nombre.visible
	var sesion = nombre_usuario != "" and nombre_bloqueado
	campo_nombre.text = nombre_usuario if sesion else ""
	campo_nombre.placeholder_text = t("no_session")
	boton_login.text = t("btn_login")
	boton_registro.text = t("btn_register")
	boton_cerrar.text = t("btn_logout")
	boton_login.visible = en_menu and not sesion
	boton_registro.visible = en_menu and not sesion
	boton_cerrar.visible = en_menu and sesion


# Pantalla secreta al entrar por la puerta dorada: fondo de K en triángulos y solo el botón ACEPTAR
var fondo_k: Node2D
func mostrar_pantalla_kkk():
	limpiar_menu()
	if is_instance_valid(fondo_k):
		fondo_k.queue_free()
	fondo_k = Node2D.new()
	menu_capa.add_child(fondo_k)
	menu_capa.move_child(fondo_k, 1)  # justo encima del fondo negro, debajo de los botones
	for cy in range(5):
		for cx in range(6):
			var ox = cx * 192 + 96
			var oy = cy * 128 + 12
			for off in [Vector2(0, 0), Vector2(-28, 48), Vector2(28, 48)]:  # 1 K arriba y 2 abajo
				var l = Label.new()
				l.text = "K"
				l.add_theme_font_size_override("font_size", 44)
				l.modulate = Color(1, 1, 1, 0.3)
				l.position = Vector2(ox + off.x - 16, oy + off.y)
				fondo_k.add_child(l)
	var aceptar = crear_boton_en(menu_caja, t("nube_aceptar"), 280, 70, 36)
	aceptar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	aceptar.pressed.connect(_on_aceptar_kkk)
	aceptar.grab_focus.call_deferred()


func mostrar_pantalla_mochila():
	limpiar_menu()
	crear_etiqueta_menu(t("mochila_found"), 52, Color(1, 0.3, 0.3))
	crear_etiqueta_menu(t("mochila_found_d"), 26, Color(0.7, 0.7, 0.7))
	var aceptar = crear_boton_en(menu_caja, t("nube_aceptar"), 280, 70, 36)
	aceptar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	aceptar.pressed.connect(mostrar_pantalla_principal)
	aceptar.grab_focus.call_deferred()


func _on_aceptar_kkk():
	if is_instance_valid(fondo_k):
		fondo_k.queue_free()
	fondo_k = null
	mostrar_pantalla_principal()


# Pantalla principal: título y una fila con LOGROS (izquierda), JUGAR (centro) y MODS (derecha)
func mostrar_pantalla_principal():
	limpiar_menu()
	menu_caja.add_theme_constant_override("separation", 8)

	var puerta_deco = ColorRect.new()
	puerta_deco.color = Color(0, 0.6, 1)
	puerta_deco.custom_minimum_size = Vector2(42, 70)
	puerta_deco.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	puerta_deco.mouse_filter = Control.MOUSE_FILTER_STOP
	puerta_deco.gui_input.connect(_on_puerta_menu_click)  # logro "Door"
	menu_caja.add_child(puerta_deco)
	animar_puerta_menu(puerta_deco)

	crear_etiqueta_menu("THE BLUE DOOR", 72, Color(0, 0.6, 1))
	crear_etiqueta_menu("BETA 5.1.6", 24, Color(0.6, 0.6, 0.6))

	var fila = HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 30)
	menu_caja.add_child(fila)

	var boton_logros = crear_boton_en(fila, t("achievements"), 220, 70, 30)
	boton_logros.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	boton_logros.pressed.connect(_transicionar_menu.bind(_on_logros_pulsado, boton_logros))

	var boton_jugar = crear_boton_en(fila, t("play"), 280, 80, 40)
	boton_jugar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	boton_jugar.pressed.connect(_transicionar_menu.bind(_on_jugar_pulsado, boton_jugar))

	var col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	fila.add_child(col)
	var boton_accesorios = crear_boton_en(col, t("accessories"), 220, 46, 24)
	boton_accesorios.pressed.connect(_transicionar_menu.bind(_on_accesorios_pulsado, boton_accesorios))
	var boton_mods = crear_boton_en(col, t("mods"), 220, 52, 30)
	boton_mods.pressed.connect(_transicionar_menu.bind(_on_mods_desde_menu, boton_mods))
	var titulo_prox = "Próximas updates" if idioma == "es" else ("Upcoming updates" if idioma == "en" else "Обновления")
	var boton_proximas = crear_boton_en(col, titulo_prox, 220, 40, 18)
	boton_proximas.pressed.connect(_transicionar_menu.bind(_on_proximas_pulsado, boton_proximas))

	var boton_multi = crear_boton_en(menu_caja, t("multiplayer"), 280, 56, 28)
	boton_multi.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	boton_multi.pressed.connect(_transicionar_menu.bind(_on_multijugador_pulsado, boton_multi))

	var boton_salir = crear_boton_en(menu_caja, t("exit_game"), 200, 50, 28)
	boton_salir.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	boton_salir.pressed.connect(_on_salir_pulsado)

	campo_nombre.visible = true
	boton_idioma.visible = true
	actualizar_check()
	boton_jugar.grab_focus.call_deferred()


# Roadmap integrado en el menú. El contenido completo también está publicado en GitHub.
const ROADMAP_URL = "https://github.com/KANSITOXSZ/The-Blue-Door/blob/main/ROADMAP.md"

func _on_proximas_pulsado():
	entradas_mods_seguidas = 0
	limpiar_menu()
	menu_caja.add_theme_constant_override("separation", 10)

	var es = idioma == "es"
	var en = idioma == "en"
	var titulo = "PRÓXIMAS ACTUALIZACIONES" if es else ("UPCOMING UPDATES" if en else "ПЛАНЫ ОБНОВЛЕНИЙ")
	crear_etiqueta_menu(titulo, 42, Color(0, 0.6, 1))

	var subtitulo = "Hoja de ruta de The Blue Door" if es else ("The Blue Door development roadmap" if en else "План развития The Blue Door")
	crear_etiqueta_menu(subtitulo, 18, Color(0.65, 0.7, 0.75))

	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(900, 390)
	scroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_caja.add_child(scroll)

	var contenido = VBoxContainer.new()
	contenido.custom_minimum_size.x = 860
	contenido.add_theme_constant_override("separation", 12)
	scroll.add_child(contenido)


	var secciones = []
	if es:
		secciones = [
			{"titulo": "ESTADO ACTUAL — BETA 5.1.x", "items": [
				"Versión actual: Beta 5.1.6",
				"Mejoras en el movimiento y la inteligencia artificial de los bots",
				"Navegación independiente y transiciones entre niveles",
				"Mejoras de colisiones, movimiento y estabilidad",
				"Optimizaciones de rendimiento y mejoras visuales",
				"Compatibilidad multijugador y estabilidad de cuentas",
				"Algunas funciones todavía necesitan desarrollo y pruebas"
			]},
			{"titulo": "BETA 5.2.0 — MEJORAS DE JUGABILIDAD", "items": [
				"Comportamiento más avanzado de los bots",
				"Mejor navegación y movimiento",
				"Transiciones entre niveles mejoradas",
				"Detalles adicionales de jugabilidad",
				"Corrección general de errores",
				"Mejoras de interfaz"
			]},
			{"titulo": "BETA 5.3.0 — ACTUALIZACIÓN VISUAL Y ANIMACIONES", "items": [
				"Nuevas animaciones de interfaz",
				"Transiciones mejoradas",
				"Efectos visuales adicionales",
				"Mejor respuesta visual durante las partidas",
				"Mejoras generales de presentación"
			]},
			{"titulo": "BETA 5.4.0 — MEJORAS MULTIJUGADOR", "items": [
				"Mayor estabilidad del multijugador",
				"Sincronización mejorada",
				"Mejor interacción entre jugadores",
				"Optimizaciones de conexión y red",
				"Corrección de errores multijugador"
			]},
			{"titulo": "BETA 5.5.0 — EXPANSIÓN DE JUGABILIDAD", "items": [
				"Funciones adicionales de juego",
				"Más desafíos",
				"Nuevas mecánicas",
				"Mejoras en los sistemas de progresión",
				"Optimizaciones adicionales"
			]},
			{"titulo": "BETA 5.8.9 — ESTABILIDAD Y PULIDO", "items": [
				"Corrección de errores críticos pendientes",
				"Mejor rendimiento general",
				"Pulido de animaciones e interfaz",
				"Mejoras de compatibilidad",
				"Revisión de los sistemas existentes",
				"Preparación para la siguiente etapa"
			]},
			{"titulo": "VERSIONES INTERMEDIAS", "items": [
				"5.1.4 — Correcciones menores de errores",
				"5.1.5 — Mejoras adicionales de estabilidad",
				"5.1.6 — Correcciones de navegación",
				"5.2.1 — Mejoras posteriores a Beta 5.2.0",
				"5.2.2 — Correcciones y optimizaciones adicionales",
				"También pueden existir versiones internas"
			]},
			{"titulo": "RETRASOS Y CAMBIOS DE DESARROLLO", "items": [
				"Las fechas de lanzamiento son estimaciones",
				"Los errores inesperados pueden retrasar una versión",
				"Los problemas de red y rendimiento requieren pruebas",
				"Las funciones incompletas pueden aplazarse o modificarse",
				"Un retraso no significa que el proyecto esté abandonado",
				"Se prioriza la estabilidad antes que publicar funciones incompletas"
			]},
			{"titulo": "HOTFIXES Y CORRECCIÓN DE ERRORES", "items": [
				"Correcciones urgentes fuera del calendario previsto",
				"Problemas de inicio de sesión y registro",
				"Protección y estabilidad de datos de cuentas",
				"Errores de conexión multijugador",
				"Correcciones de comportamiento de bots",
				"Problemas de jugabilidad e interfaz"
			]},
			{"titulo": "SISTEMA DE VERSIONES", "items": [
				"Formato: Major.Minor.Patch",
				"5.0.0 — Nueva etapa principal",
				"5.1.0 — Nueva actualización de desarrollo",
				"5.1.1 — Correcciones y errores",
				"5.1.2 — Mejoras adicionales",
				"5.2.0 — Nueva etapa de desarrollo",
				"El número puede cambiar según el contenido de cada actualización"
			]},
			{"titulo": "BETA-PRE 1.2.0 — LAUNCHER Y VERSIONES", "items": [
				"Launcher mejorado",
				"Selector de versiones",
				"Gestión de actualizaciones",
				"Instalación más sencilla",
				"Mejor organización del proyecto",
				"Etapa futura sin fecha de lanzamiento garantizada"
			]},
			{"titulo": "PRINCIPIOS DE DESARROLLO", "items": [
				"Estabilidad antes que nuevas funciones",
				"Conservar el multijugador existente",
				"Proteger cuentas y datos guardados",
				"Mejorar el rendimiento",
				"Corregir errores reportados",
				"Introducir funciones progresivamente",
				"Probar los cambios importantes antes de publicarlos"
			]},
			{"titulo": "AVISO IMPORTANTE", "items": [
				"Este roadmap puede cambiar durante el desarrollo",
				"Las funciones pueden modificarse, retrasarse o eliminarse",
				"Algunas versiones pueden omitirse o reemplazarse",
				"No todas las funciones planeadas están garantizadas",
				"Se prioriza un juego estable y funcional"
			]}
		]
	elif en:
		secciones = [
			{"titulo": "CURRENT STATUS — BETA 5.1.x", "items": [
				"Current version: Beta 5.1.6",
				"Bot movement and artificial intelligence improvements",
				"Independent navigation and level transitions",
				"Collision, movement and stability improvements",
				"Performance optimizations and visual improvements",
				"Multiplayer compatibility and account stability",
				"Some features still require development and testing"
			]},
			{"titulo": "BETA 5.2.0 — GAMEPLAY IMPROVEMENTS", "items": [
				"More advanced bot behavior",
				"Better navigation and movement",
				"Improved level transitions",
				"Additional gameplay details",
				"General bug fixes",
				"Interface improvements"
			]},
			{"titulo": "BETA 5.3.0 — VISUAL AND ANIMATION UPDATE", "items": [
				"New interface animations",
				"Improved transitions",
				"Additional visual effects",
				"Better gameplay feedback",
				"General presentation improvements"
			]},
			{"titulo": "BETA 5.4.0 — MULTIPLAYER IMPROVEMENTS", "items": [
				"Improved multiplayer stability",
				"Better synchronization",
				"Improved player interaction",
				"Connection and network optimizations",
				"General multiplayer bug fixes"
			]},
			{"titulo": "BETA 5.5.0 — GAMEPLAY EXPANSION", "items": [
				"Additional gameplay features",
				"More challenges",
				"New mechanics",
				"Improved progression systems",
				"Further optimization"
			]},
			{"titulo": "BETA 5.8.9 — STABILITY AND POLISH", "items": [
				"Fix remaining critical bugs",
				"Improve overall performance",
				"Polish animations and interface",
				"Improve compatibility",
				"Review existing systems",
				"Prepare for the next development stage"
			]},
			{"titulo": "INTERMEDIATE VERSIONS", "items": [
				"5.1.4 — Minor bug fixes",
				"5.1.5 — Additional stability improvements",
				"5.1.6 — Navigation corrections",
				"5.2.1 — Improvements after Beta 5.2.0",
				"5.2.2 — Additional fixes and optimizations",
				"Some versions may only be used internally"
			]},
			{"titulo": "DELAYS AND DEVELOPMENT CHANGES", "items": [
				"Release dates are estimates",
				"Unexpected bugs may delay an update",
				"Network and performance issues require testing",
				"Incomplete features may be postponed or changed",
				"A delay does not mean the project is abandoned",
				"Stability takes priority over unfinished releases"
			]},
			{"titulo": "HOTFIXES AND BUG FIXES", "items": [
				"Emergency fixes outside the original schedule",
				"Login and registration corrections",
				"Account data protection and stability",
				"Multiplayer connection fixes",
				"Bot behavior corrections",
				"Gameplay and interface fixes"
			]},
			{"titulo": "VERSION NUMBERING", "items": [
				"Format: Major.Minor.Patch",
				"5.0.0 — Major development stage",
				"5.1.0 — New development update",
				"5.1.1 — Bug fixes and corrections",
				"5.1.2 — Additional improvements",
				"5.2.0 — New development stage",
				"Version numbers may change depending on update scope"
			]},
			{"titulo": "BETA-PRE 1.2.0 — LAUNCHER AND VERSIONS", "items": [
				"Improved launcher",
				"Version selection",
				"Update management",
				"Better installation experience",
				"Improved project organization",
				"Future stage with no guaranteed release date"
			]},
			{"titulo": "DEVELOPMENT PRINCIPLES", "items": [
				"Stability before new features",
				"Preserve existing multiplayer functionality",
				"Protect accounts and saved data",
				"Improve performance",
				"Fix reported bugs",
				"Introduce features progressively",
				"Test important changes before public releases"
			]},
			{"titulo": "IMPORTANT NOTICE", "items": [
				"This roadmap may change during development",
				"Features may be modified, postponed or removed",
				"Some versions may be skipped or replaced",
				"Not every planned feature is guaranteed",
				"A stable and functional game comes first"
			]}
		]
	else:
		secciones = [
			{"titulo": "ТЕКУЩИЙ СТАТУС — BETA 5.1.x", "items": [
				"Текущая версия: Beta 5.1.6",
				"Улучшение движения и искусственного интеллекта ботов",
				"Независимая навигация и переходы между уровнями",
				"Улучшение столкновений, движения и стабильности",
				"Оптимизация производительности и визуальные улучшения",
				"Совместимость мультиплеера и стабильность аккаунтов",
				"Некоторые функции всё ещё требуют разработки и тестирования"
			]},
			{"titulo": "BETA 5.2.0 — УЛУЧШЕНИЕ ИГРОВОГО ПРОЦЕССА", "items": [
				"Более продвинутое поведение ботов",
				"Улучшенная навигация и движение",
				"Улучшенные переходы между уровнями",
				"Дополнительные игровые детали",
				"Общее исправление ошибок",
				"Улучшения интерфейса"
			]},
			{"titulo": "BETA 5.3.0 — ВИЗУАЛЬНОЕ ОБНОВЛЕНИЕ И АНИМАЦИИ", "items": [
				"Новые анимации интерфейса",
				"Улучшенные переходы",
				"Дополнительные визуальные эффекты",
				"Улучшенная обратная связь во время игры",
				"Общее улучшение оформления"
			]},
			{"titulo": "BETA 5.4.0 — УЛУЧШЕНИЯ МУЛЬТИПЛЕЕРА", "items": [
				"Повышение стабильности мультиплеера",
				"Улучшенная синхронизация",
				"Лучшее взаимодействие игроков",
				"Оптимизация соединения и сети",
				"Исправление ошибок мультиплеера"
			]},
			{"titulo": "BETA 5.5.0 — РАСШИРЕНИЕ ИГРОВОГО ПРОЦЕССА", "items": [
				"Дополнительные игровые функции",
				"Больше испытаний",
				"Новые механики",
				"Улучшение системы прогресса",
				"Дополнительная оптимизация"
			]},
			{"titulo": "BETA 5.8.9 — СТАБИЛЬНОСТЬ И ПОЛИРОВКА", "items": [
				"Исправление оставшихся критических ошибок",
				"Улучшение общей производительности",
				"Доработка анимаций и интерфейса",
				"Улучшение совместимости",
				"Проверка существующих систем",
				"Подготовка к следующему этапу разработки"
			]},
			{"titulo": "ПРОМЕЖУТОЧНЫЕ ВЕРСИИ", "items": [
				"5.1.4 — Небольшие исправления ошибок",
				"5.1.5 — Дополнительное повышение стабильности",
				"5.1.6 — Исправления навигации",
				"5.2.1 — Улучшения после Beta 5.2.0",
				"5.2.2 — Дополнительные исправления и оптимизация",
				"Некоторые версии могут использоваться только внутри проекта"
			]},
			{"titulo": "ЗАДЕРЖКИ И ИЗМЕНЕНИЯ РАЗРАБОТКИ", "items": [
				"Даты выхода являются предварительными",
				"Неожиданные ошибки могут задержать обновление",
				"Проблемы сети и производительности требуют тестирования",
				"Незавершённые функции могут быть отложены или изменены",
				"Задержка не означает отказ от проекта",
				"Стабильность важнее выпуска незавершённых функций"
			]},
			{"titulo": "HOTFIX И ИСПРАВЛЕНИЯ ОШИБОК", "items": [
				"Срочные исправления вне первоначального графика",
				"Исправления входа и регистрации",
				"Защита данных аккаунтов и стабильность",
				"Исправления подключения мультиплеера",
				"Исправления поведения ботов",
				"Исправления игрового процесса и интерфейса"
			]},
			{"titulo": "НУМЕРАЦИЯ ВЕРСИЙ", "items": [
				"Формат: Major.Minor.Patch",
				"5.0.0 — Основной этап разработки",
				"5.1.0 — Новое обновление разработки",
				"5.1.1 — Исправления ошибок",
				"5.1.2 — Дополнительные улучшения",
				"5.2.0 — Новый этап разработки",
				"Номер версии может меняться в зависимости от масштаба обновления"
			]},
			{"titulo": "BETA-PRE 1.2.0 — LAUNCHER И ВЕРСИИ", "items": [
				"Улучшенный лаунчер",
				"Выбор версий",
				"Управление обновлениями",
				"Упрощённая установка",
				"Улучшенная организация проекта",
				"Будущий этап без гарантированной даты выхода"
			]},
			{"titulo": "ПРИНЦИПЫ РАЗРАБОТКИ", "items": [
				"Стабильность важнее новых функций",
				"Сохранение существующего мультиплеера",
				"Защита аккаунтов и сохранённых данных",
				"Улучшение производительности",
				"Исправление сообщённых ошибок",
				"Постепенное добавление новых функций",
				"Тестирование важных изменений перед выпуском"
			]},
			{"titulo": "ВАЖНОЕ УВЕДОМЛЕНИЕ", "items": [
				"Этот план может измениться в процессе разработки",
				"Функции могут быть изменены, отложены или удалены",
				"Некоторые версии могут быть пропущены или заменены",
				"Не все запланированные функции гарантированы",
				"Приоритет — стабильная и функциональная игра"
			]}
		]

	for seccion in secciones:
		var encabezado = Label.new()
		encabezado.text = seccion["titulo"]
		encabezado.add_theme_font_size_override("font_size", 22)
		encabezado.modulate = Color(0.25, 0.7, 1.0)
		encabezado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		contenido.add_child(encabezado)

		for punto in seccion["items"]:
			var linea = Label.new()
			linea.text = "• " + punto
			linea.add_theme_font_size_override("font_size", 17)
			linea.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			linea.custom_minimum_size.x = 830
			contenido.add_child(linea)

	var boton_github_texto = "VER ROADMAP COMPLETO EN GITHUB" if es else ("VIEW FULL ROADMAP ON GITHUB" if en else "ОТКРЫТЬ ROADMAP НА GITHUB")
	var boton_github = crear_boton_en(menu_caja, boton_github_texto, 420, 52, 20)
	boton_github.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	boton_github.pressed.connect(_abrir_roadmap_github)

	var volver_texto = t("back")
	var volver = crear_boton_en(menu_caja, volver_texto, 240, 52, 28)
	volver.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	volver.pressed.connect(mostrar_pantalla_principal)
	volver.grab_focus.call_deferred()


func _abrir_roadmap_github():
	OS.shell_open(ROADMAP_URL)


# Click en la puerta azul del menú: logro "Door" (solo la primera vez)
func _on_puerta_menu_click(event):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if logro_door:
			return
		logro_door = true
		guardar_logros()
		var aviso = Label.new()
		aviso.text = t("unlock_door")
		aviso.add_theme_font_size_override("font_size", 28)
		aviso.modulate = Color(1, 0.84, 0)
		aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		aviso.position = Vector2(0, 585)
		aviso.size = Vector2(1152, 40)
		menu_capa.add_child(aviso)
		await get_tree().create_timer(2.5).timeout
		if is_instance_valid(aviso):
			aviso.queue_free()


# Cierra el juego (en PC cierra la ventana, en teléfono vuelve al sistema)
func _on_salir_pulsado():
	guardar_logros()  # se guarda el mod de la última vez
	get_tree().quit()


# Quita lo que hay en el menú para mostrar otra pantalla
func limpiar_menu():
	if campo_nombre:
		campo_nombre.visible = false  # el nombre solo se ve en la pantalla principal
		boton_check.visible = false
		actualizar_check()
		boton_idioma.visible = false
		panel_idioma.visible = false
	menu_caja.add_theme_constant_override("separation", 20)
	for hijo in menu_caja.get_children():
		menu_caja.remove_child(hijo)
		hijo.queue_free()


# Animaciones de interfaz de la beta 4.0.
# Se ejecutan en el menú pausado, por lo que no añaden trabajo al bucle de juego.
func animar_entrada_menu(control: Control):
	if not menu_animaciones_activas or not is_instance_valid(control):
		return

	var orden = 0
	if control.get_parent() is Control:
		orden = maxi(0, control.get_parent().get_child_count() - 1)

	var alpha_final = control.modulate.a
	control.modulate.a = 0.0

	if control is Button:
		control.pivot_offset = control.custom_minimum_size * 0.5
		control.scale = Vector2(0.94, 0.94)

	var tween = control.create_tween()
	tween.tween_interval(minf(float(orden) * 0.025, 0.28))
	tween.tween_property(control, "modulate:a", alpha_final, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if control is Button:
		tween.parallel().tween_property(control, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func configurar_boton_animado(boton: Button):
	if not menu_animaciones_activas:
		return
	boton.pivot_offset = boton.custom_minimum_size * 0.5
	boton.mouse_entered.connect(_animar_boton_menu.bind(boton, 1.045))
	boton.mouse_exited.connect(_animar_boton_menu.bind(boton, 1.0))
	boton.focus_entered.connect(_animar_boton_menu.bind(boton, 1.035))
	boton.focus_exited.connect(_animar_boton_menu.bind(boton, 1.0))
	boton.button_down.connect(_animar_boton_menu.bind(boton, 0.96))
	boton.button_up.connect(_menu_boton_soltar.bind(boton))
	animar_entrada_menu(boton)


func _animar_boton_menu(boton: Button, factor: float):
	if not is_instance_valid(boton):
		return
	if boton.has_meta("menu_tween"):
		var anterior = boton.get_meta("menu_tween")
		if anterior is Tween:
			anterior.kill()

	var tween = boton.create_tween()
	boton.set_meta("menu_tween", tween)
	tween.tween_property(boton, "scale", Vector2.ONE * factor, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _menu_boton_soltar(boton: Button):
	if not is_instance_valid(boton):
		return
	_animar_boton_menu(boton, 1.045 if boton.is_hovered() or boton.has_focus() else 1.0)


func animar_puerta_menu(puerta: ColorRect):
	if not menu_animaciones_activas:
		return
	var tween = puerta.create_tween().set_loops()
	tween.tween_property(puerta, "color", Color(0.12, 0.72, 1.0), 1.15).set_trans(Tween.TRANS_SINE)
	tween.tween_property(puerta, "color", Color(0.0, 0.42, 0.85), 1.15).set_trans(Tween.TRANS_SINE)


func crear_etiqueta_menu(texto: String, tamano: int, color: Color) -> Label:
	var etiqueta = Label.new()
	etiqueta.text = texto
	etiqueta.add_theme_font_size_override("font_size", tamano)
	etiqueta.modulate = color
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_caja.add_child(etiqueta)
	animar_entrada_menu(etiqueta)
	return etiqueta


func crear_boton_en(padre: Node, texto: String, ancho: int, alto: int, fuente: int) -> Button:
	var boton = Button.new()
	boton.text = texto
	boton.custom_minimum_size = Vector2(ancho, alto)
	boton.add_theme_font_size_override("font_size", fuente)
	padre.add_child(boton)
	configurar_boton_animado(boton)
	return boton


# Botón MODS del menú principal: si entras 10 veces seguidas (sin pasar por Logros ni Jugar)
# se desbloquea el nombre de usuario para poder cambiarlo otra vez.
func _on_mods_desde_menu():
	entradas_mods_seguidas += 1
	if entradas_mods_seguidas >= ENTRADAS_PARA_CAMBIAR_NOMBRE:
		entradas_mods_seguidas = 0
		pass  # antes desbloqueaba el nombre; ahora el nombre es de la cuenta
	_on_mods_pulsado()


# MODS: lista con foto (letras), descripción y botón INSTALAR / USAR / ACTIVO
func _on_mods_pulsado(logro_nuevo = false, pagina = 0):
	pagina_mods = pagina
	limpiar_menu()
	menu_caja.add_theme_constant_override("separation", 6)
	crear_etiqueta_menu(t("mods_title") % (pagina_mods + 1), 52, Color(0, 0.6, 1))

	var inicio = pagina_mods * 5
	var fin = mini(inicio + 5, lista_mods.size())
	for i in range(inicio, fin):
		crear_fila_mod(lista_mods[i])

	if logro_nuevo:
		crear_etiqueta_menu(t("unlock_modder"), 26, Color(1, 0.84, 0))
	if aviso_nombre_pendiente:
		aviso_nombre_pendiente = false
		crear_etiqueta_menu(t("name_unlocked"), 26, Color(0.4, 1, 0.4))

	var fila_paginas = HBoxContainer.new()
	fila_paginas.alignment = BoxContainer.ALIGNMENT_CENTER
	fila_paginas.add_theme_constant_override("separation", 20)
	menu_caja.add_child(fila_paginas)
	if pagina_mods > 0:
		var anterior = crear_boton_flecha(fila_paginas, false)
		anterior.pressed.connect(_on_mods_pulsado.bind(false, pagina_mods - 1))
	var volver = crear_boton_en(fila_paginas, t("back"), 240, 60, 30)
	volver.pressed.connect(_volver_de_mods)
	if pagina_mods < 1:
		var siguiente = crear_boton_flecha(fila_paginas, true)
		siguiente.pressed.connect(_on_mods_pulsado.bind(false, pagina_mods + 1))
	volver.grab_focus.call_deferred()


func _on_accesorios_pulsado():
	entradas_mods_seguidas = 0  # entrar a otra pantalla rompe la racha de entradas a Mods
	limpiar_menu()
	menu_caja.add_theme_constant_override("separation", 12)
	crear_etiqueta_menu(t("accessories"), 52, Color(0, 0.6, 1))
	for acc in lista_accesorios:
		crear_fila_accesorio(acc)
	var volver = crear_boton_menu(t("back"))
	volver.custom_minimum_size = Vector2(240, 60)
	volver.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	volver.pressed.connect(_volver_de_mods)
	volver.grab_focus.call_deferred()


func crear_fila_accesorio(acc: Dictionary):
	var fila = HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 20)
	menu_caja.add_child(fila)
	var foto = ColorRect.new()
	foto.color = acc["fondo"]
	foto.custom_minimum_size = Vector2(66, 66)
	fila.add_child(foto)
	var letras = Label.new()
	letras.text = acc["letras"]
	letras.add_theme_font_size_override("font_size", 28)
	letras.add_theme_color_override("font_color", acc["texto"])
	letras.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letras.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	foto.add_child(letras)
	letras.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var textos = VBoxContainer.new()
	textos.custom_minimum_size = Vector2(560, 0)
	textos.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_child(textos)
	var bloqueado = not accesorio_desbloqueado(acc["id"])
	var nombre = Label.new()
	nombre.text = "???" if bloqueado else t("mod_" + acc["id"] + "_n")
	nombre.add_theme_font_size_override("font_size", 28)
	textos.add_child(nombre)
	var desc = Label.new()
	desc.text = t("mod_" + acc["id"] + "_lock") if bloqueado else t("mod_" + acc["id"] + "_d")
	desc.add_theme_font_size_override("font_size", 18)
	desc.modulate = Color(0.65, 0.65, 0.65)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	textos.add_child(desc)
	var boton = crear_boton_en(fila, "", 200, 54, 24)
	if bloqueado:
		boton.text = t("mod_locked_btn")
		boton.disabled = true
	else:
		boton.text = t("acc_remove") if accesorio_activo == acc["id"] else t("acc_equip")
		boton.pressed.connect(_equipar_accesorio.bind(acc["id"]))


func _equipar_accesorio(id: String):
	if not accesorio_desbloqueado(id):
		return
	accesorio_activo = "" if accesorio_activo == id else id
	guardar_logros()
	_on_accesorios_pulsado()


func _volver_de_mods():
	menu_caja.add_theme_constant_override("separation", 20)
	_transicionar_menu(mostrar_pantalla_principal)


# Una fila de la lista de mods: [foto con letras]  nombre + descripción  [botón]
func crear_fila_mod(mod: Dictionary):
	var fila = HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 20)
	menu_caja.add_child(fila)

	# Foto del mod: un cuadro de color con sus letras
	var foto = ColorRect.new()
	foto.color = mod["fondo"]
	foto.custom_minimum_size = Vector2(66, 66)  # chica para que quepan 5 mods
	fila.add_child(foto)
	if mod["id"] == "kkk":
		# Logo de The TRIPLE K: tres K en triángulo (1 arriba y 2 abajo)
		for pos_k in [Vector2(24, -1), Vector2(7, 28), Vector2(41, 28)]:
			var k = Label.new()
			k.text = "K"
			k.add_theme_font_size_override("font_size", 28)
			k.add_theme_color_override("font_color", mod["texto"])
			k.position = pos_k
			foto.add_child(k)
	else:
		var letras = Label.new()
		letras.text = mod["letras"]
		letras.add_theme_font_size_override("font_size", 28 if mod["letras"].length() <= 3 else 22)
		letras.add_theme_color_override("font_color", mod["texto"])
		letras.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		letras.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		foto.add_child(letras)
		letras.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Nombre y descripción
	var textos = VBoxContainer.new()
	textos.custom_minimum_size = Vector2(560, 0)
	textos.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_child(textos)
	var bloqueado = not mod_desbloqueado(mod["id"])
	var nombre = Label.new()
	nombre.text = "???" if bloqueado else t("mod_" + mod["id"] + "_n")
	nombre.add_theme_font_size_override("font_size", 28)
	nombre.modulate = Color(1, 1, 1)
	textos.add_child(nombre)
	var desc = Label.new()
	desc.text = t("mod_locked_desc") if bloqueado else t("mod_" + mod["id"] + "_d")
	desc.add_theme_font_size_override("font_size", 18)
	desc.modulate = Color(0.65, 0.65, 0.65)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	textos.add_child(desc)

	# Botón según el estado del mod
	var boton = crear_boton_en(fila, "", 200, 54, 24)
	if bloqueado:
		boton.text = t("mod_locked_btn")
		boton.disabled = true
	elif mod["id"] == mod_activo:
		boton.text = t("mod_active")
		boton.disabled = true
	elif mods_instalados.has(mod["id"]):
		boton.text = t("mod_use")
		boton.pressed.connect(_usar_mod.bind(mod["id"]))
	else:
		boton.text = t("mod_install")
		boton.pressed.connect(_instalar_mod.bind(mod["id"]))


# Algunos mods hay que ganárselos: ILS se desbloquea al matar al slime gigante del nivel 40
func mod_desbloqueado(id: String) -> bool:
	if id == "ils":
		return logro_slimekiller
	if id == "kkk":
		return kkk_desbloqueado
	return true


# Un accesorio se desbloquea con su logro (el pico, con "Minero")
func accesorio_desbloqueado(id: String) -> bool:
	if id == "minero":
		return logro_minero
	if id == "pistolas":
		return logro_pistolas
	if id == "mochila":
		return logro_mochila
	return false


# Instalar un mod (el logro "Modder" se consigue con el primero que instales)
func _instalar_mod(id: String):
	if not mod_desbloqueado(id):
		return
	if not mods_instalados.has(id):
		mods_instalados.append(id)
	var primera_vez = not logro_modder
	logro_modder = true
	guardar_logros()
	_on_mods_pulsado(primera_vez, pagina_mods)


func _usar_mod(id: String):
	if not mod_desbloqueado(id):
		return
	mod_activo = id
	guardar_logros()
	_on_mods_pulsado(false, pagina_mods)


# Colores y caras de los bloques según el mod activo (null = juego base)
func obtener_skin(rojo: bool):
	match mod_activo:
		"ilp":
			if rojo:
				return {"color": Color(0.6, 0.2, 0.85), "cara": ">:3"}
			return {"color": Color(1, 0.55, 0.75), "cara": ":3"}
		"ily":
			if rojo:
				return {"color": Color(1, 0.55, 0.05), "cara": ""}
			return {"color": Color(0.93, 0.85, 0.5), "cara": ""}  # amarillo suave
		"ilg":
			if rojo:
				return {"color": Color(0.5, 0.8, 0.5), "cara": ""}  # verde claro suave
			return {"color": Color(0.1, 0.4, 0.15), "cara": ""}  # verde oscuro
		"ils":
			# ILS reutiliza el modelo habitual de slime: verde en bloques blancos y rojo en bloques rojos.
			if rojo:
				return {"color": Color(0.9, 0.05, 0.05), "cara": ""}
			return {"color": Color(0.25, 0.85, 0.3), "cara": ""}
		"ilb":
			if rojo:
				return {"color": Color(0.2, 0.5, 0.75), "cara": ""}  # celeste oscuro
			return {"color": Color(0.02, 0.04, 0.18), "cara": ""}  # azul muy oscuro
		"kkk":
			# The TRIPLE K: normales negros con K blanca; los malos, al revés
			if rojo:
				return {"color": Color(1, 1, 1), "cara": "K", "cara_color": Color(0, 0, 0), "cara_tam": 44}
			return {"color": Color(0.02, 0.02, 0.02), "cara": "K", "cara_color": Color(1, 1, 1), "cara_tam": 44}
	return null


# Cubre un bloque con un cuadro de color (y una carita si el mod la tiene)
func poner_skin(bloque: Node, skin: Dictionary):
	var cubierta = ColorRect.new()
	cubierta.size = Vector2(tamaño_bloque, tamaño_bloque)
	cubierta.color = skin["color"]
	cubierta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bloque.add_child(cubierta)

	if mod_activo == "ils":
		# Usa el mismo modelo visual de los slimes normales/enemigos, sin inventar otra textura.
		cubierta.color = Color(0, 0, 0, 0)
		agregar_modelo_slime(cubierta, Vector2(tamaño_bloque, tamaño_bloque), skin["color"])
	elif skin["cara"] != "":
		var cara = Label.new()
		cara.text = skin["cara"]
		cara.add_theme_font_size_override("font_size", int(skin.get("cara_tam", 26)))
		cara.add_theme_color_override("font_color", skin.get("cara_color", Color(0.25, 0.05, 0.2)))
		cara.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cara.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cara.size = Vector2(tamaño_bloque, tamaño_bloque)
		cara.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cubierta.add_child(cara)


# LOGROS: 3 espacios. Los que no se han descubierto muestran "..."
# Logro 1: "¿End?" (terminar la Alpha). Logro 2: "Gold" (conseguir el corazón dorado).
func _on_logros_pulsado(pagina = 0):
	entradas_mods_seguidas = 0  # entrar a otra pantalla rompe la racha de entradas a Mods
	limpiar_menu()
	menu_caja.add_theme_constant_override("separation", 6)  # 4 logros: menos espacio para que quepan
	crear_etiqueta_menu(t("achievements_title") % (pagina + 1), 52, Color(0, 0.6, 1))

	if pagina == 0:
		mostrar_logro(logro_end, t("ach_end_n"), t("ach_end_d"))
		mostrar_logro(logro_gold, t("ach_gold_n"), t("ach_gold_d"))
		mostrar_logro(logro_modder, t("ach_modder_n"), t("ach_modder_d"))
		# Hitbox master tiene una flecha: muestra su "raíz" de logros (Hitbox master II)
		mostrar_logro(logro_hitbox, t("ach_hitbox_n"), t("ach_hitbox_d"), _on_raiz_hitbox_pulsada)
	elif pagina == 1:
		# Página 2: Door, Slime killer, Rompe piedras y Sticky situation
		mostrar_logro(logro_door, t("ach_door_n"), t("ach_door_d"))
		mostrar_logro(logro_slimekiller, t("ach_slime_n"), t("ach_slime_d"))
		mostrar_logro(logro_piedras, t("ach_piedras_n"), t("ach_piedras_d"))
		mostrar_logro(logro_sticky, t("ach_sticky_n"), t("ach_sticky_d"))
	else:
		# Página 3: aquí van los logros nuevos de cada update (Minero + espacios sin descubrir)
		mostrar_logro(logro_minero, t("ach_minero_n"), t("ach_minero_d"))
		mostrar_logro(false, "", "")
		mostrar_logro(false, "", "")
		mostrar_logro(false, "", "")

	# Fila inferior: [flecha izquierda]  VOLVER  [flecha derecha]
	var fila = HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 20)
	menu_caja.add_child(fila)

	if pagina > 0:
		var anterior = crear_boton_flecha(fila, false)
		anterior.pressed.connect(_on_logros_pulsado.bind(pagina - 1))
	var volver = crear_boton_en(fila, t("back"), 240, 60, 36)
	volver.pressed.connect(_volver_de_mods)
	volver.grab_focus.call_deferred()
	if pagina < 2:
		var siguiente = crear_boton_flecha(fila, true)
		siguiente.pressed.connect(_on_logros_pulsado.bind(pagina + 1))
	# Flecha hacia arriba: la página especial de SECRETOS
	var arriba = Button.new()
	arriba.custom_minimum_size = Vector2(70, 60)
	var punta = Polygon2D.new()
	punta.polygon = PackedVector2Array([Vector2(-16, 10), Vector2(0, -14), Vector2(16, 10)])
	punta.position = Vector2(35, 30)
	punta.color = Color(1, 0.84, 0)
	arriba.add_child(punta)
	fila.add_child(arriba)
	arriba.pressed.connect(_on_secretos_pulsado)


# Página especial SECRETOS: logros escondidos
func _on_secretos_pulsado():
	limpiar_menu()
	menu_caja.add_theme_constant_override("separation", 6)
	crear_etiqueta_menu(t("secrets_title"), 52, Color(1, 0.84, 0))
	mostrar_logro(kkk_desbloqueado, t("ach_kkk_n"), t("ach_kkk_d"))
	mostrar_logro(logro_mochila, t("ach_mochila_n"), t("ach_mochila_d"))
	mostrar_logro(false, "", "")
	mostrar_logro(false, "", "")
	var volver = crear_boton_en(menu_caja, t("back"), 240, 60, 36)
	volver.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	volver.pressed.connect(_on_logros_pulsado.bind(0))
	volver.grab_focus.call_deferred()


# Botón con una flecha dibujada (derecha o izquierda) para cambiar de página
func crear_boton_flecha(padre: Node, hacia_derecha: bool) -> Button:
	var boton = Button.new()
	boton.custom_minimum_size = Vector2(70, 60)
	var flecha = Polygon2D.new()
	var puntos = PackedVector2Array([Vector2(-10, -16), Vector2(14, 0), Vector2(-10, 16)])
	if not hacia_derecha:
		puntos = PackedVector2Array([Vector2(10, -16), Vector2(-14, 0), Vector2(10, 16)])
	flecha.polygon = puntos
	flecha.position = Vector2(35, 30)
	flecha.color = Color(1, 1, 1)
	boton.add_child(flecha)
	padre.add_child(boton)
	configurar_boton_animado(boton)
	return boton


# Un logro en la lista: si no se ha conseguido muestra "...".
# Si tiene logros "hijos" (más niveles de su categoría) y ya lo conseguiste, aparece una flecha al lado.
func mostrar_logro(conseguido: bool, nombre: String, descripcion: String, al_expandir: Callable = Callable()):
	if not conseguido:
		crear_etiqueta_menu("...", 38, Color(0.6, 0.6, 0.6))
		return

	if al_expandir.is_valid():
		var fila = HBoxContainer.new()
		fila.alignment = BoxContainer.ALIGNMENT_CENTER
		fila.add_theme_constant_override("separation", 20)
		menu_caja.add_child(fila)
		var textos = VBoxContainer.new()
		textos.add_theme_constant_override("separation", 0)
		fila.add_child(textos)
		crear_etiqueta_en(textos, nombre, 38, Color(1, 0.84, 0))
		crear_etiqueta_en(textos, descripcion, 20, Color(0.6, 0.6, 0.6))
		var flecha = crear_boton_flecha(fila, true)
		flecha.pressed.connect(al_expandir)
	else:
		crear_etiqueta_menu(nombre, 38, Color(1, 0.84, 0))
		crear_etiqueta_menu(descripcion, 20, Color(0.6, 0.6, 0.6))


func crear_etiqueta_en(padre: Node, texto: String, tamano: int, color: Color) -> Label:
	var etiqueta = Label.new()
	etiqueta.text = texto
	etiqueta.add_theme_font_size_override("font_size", tamano)
	etiqueta.modulate = color
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	padre.add_child(etiqueta)
	return etiqueta


# "Raíz" de logros de Hitbox master: el logro principal arriba y de él sale Hitbox master II
func _on_raiz_hitbox_pulsada():
	limpiar_menu()
	menu_caja.add_theme_constant_override("separation", 8)
	crear_etiqueta_menu(t("ach_hitbox_n").to_upper(), 52, Color(0, 0.6, 1))

	mostrar_logro(logro_hitbox, t("ach_hitbox_n"), t("ach_hitbox_d"))

	# Línea que une el logro principal con el que sale de él
	var linea = ColorRect.new()
	linea.custom_minimum_size = Vector2(6, 40)
	linea.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	linea.color = Color(1, 0.84, 0) if logro_hitbox2 else Color(0.4, 0.4, 0.4)
	menu_caja.add_child(linea)

	mostrar_logro(logro_hitbox2, t("ach_hitbox2_n"), t("ach_hitbox2_d"))

	var volver = crear_boton_menu(t("back"))
	volver.custom_minimum_size = Vector2(240, 60)
	volver.pressed.connect(_on_logros_pulsado.bind(0))
	volver.grab_focus.call_deferred()


func _on_jugar_pulsado():
	# Segunda pantalla del menú: ¿En qué juegas?
	nube_sincronizar()  # trae/sube tus datos de la nube según tu nombre de usuario
	entradas_mods_seguidas = 0
	limpiar_menu()

	var pregunta = Label.new()
	pregunta.text = t("which_device")
	pregunta.add_theme_font_size_override("font_size", 56)
	pregunta.modulate = Color(0, 0.6, 1)
	pregunta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_caja.add_child(pregunta)

	var boton_pc = crear_boton_menu("PC")
	boton_pc.pressed.connect(_elegir_dispositivo.bind("pc"))

	var boton_laptop = crear_boton_menu("LAPTOP")
	boton_laptop.pressed.connect(_elegir_dispositivo.bind("laptop"))

	var boton_telefono = crear_boton_menu(t("phone"))
	boton_telefono.pressed.connect(_elegir_dispositivo.bind("telefono"))

	# Flecha para volver al menú principal
	crear_flecha_volver(mostrar_pantalla_principal)

	boton_pc.grab_focus.call_deferred()


# Flecha para devolverse a la pantalla anterior (centrada, abajo)
func crear_flecha_volver(destino: Callable) -> Button:
	var fila = HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	menu_caja.add_child(fila)
	var flecha = crear_boton_flecha(fila, false)
	flecha.pressed.connect(destino)
	return flecha


# ==========================================
# MULTIJUGADOR (Parte 1: salas, lobby y modo RACE)
# ==========================================
# Conexión gratis sin servidor: el que crea la sala es el "host" y el código de la sala es su IP codificada.
# Más adelante se puede cambiar por un servidor: solo habría que cambiar mp_crear_sala() y mp_unirse().
const PUERTO_MP = 24680
const VERSION_MP = "1.0.2"
const ALFABETO_COD = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const COLORES_MP = [Color(0.3, 0.8, 1), Color(1, 0.55, 0.3), Color(0.5, 1, 0.4), Color(1, 0.9, 0.3)]
const META_OPCIONES = [3, 5, 10, 15, 20, 25, 30, 40, 45]

# >>> PON AQUÍ LA DIRECCIÓN DE TU RELAY (ej: "wss://mi-relay.onrender.com"). Vacío = solo misma red Wi-Fi (códigos largos).
var url_relay = "wss://the-blue-door-relay.onrender.com"

# Transporte por relay: el juego se conecta por WebSocket a un servidor intermedio (relay.js),
# así funciona entre redes distintas sin abrir puertos. Hace el mismo papel que ENetMultiplayerPeer.
class RelayPeer extends MultiplayerPeerExtension:
	signal relay_codigo(codigo)
	signal relay_error(mensaje)
	var ws = WebSocketPeer.new()
	var estado = MultiplayerPeer.CONNECTION_DISCONNECTED
	var mi_id = 0
	var servidor = false
	var cola = []
	var objetivo = 0
	var modo = MultiplayerPeer.TRANSFER_MODE_RELIABLE
	var canal = 0
	var rechazar = false
	var peticion = {}
	var abierto = false
	var ips = {}
	var url = ""
	var intentos = 0
	var proximo = 0
	var detalle = ""

	func _conectar() -> int:
		ws = WebSocketPeer.new()
		abierto = false
		return ws.connect_to_url(url)

	func iniciar_host(url_: String) -> int:
		servidor = true
		mi_id = 1
		peticion = {"op": "host"}
		estado = MultiplayerPeer.CONNECTION_CONNECTED
		url = url_
		return _conectar()

	func iniciar_cliente(url_: String, codigo: String) -> int:
		servidor = false
		peticion = {"op": "join", "code": codigo}
		estado = MultiplayerPeer.CONNECTION_CONNECTING
		url = url_
		return _conectar()

	func _poll() -> void:
		if estado == MultiplayerPeer.CONNECTION_DISCONNECTED:
			return
		ws.poll()
		var st = ws.get_ready_state()
		if st == WebSocketPeer.STATE_OPEN:
			if not abierto:
				abierto = true
				ws.send_text(JSON.stringify(peticion))
			while ws.get_available_packet_count() > 0:
				var pkt = ws.get_packet()
				if ws.was_string_packet():
					var d = JSON.parse_string(pkt.get_string_from_utf8())
					if d is Dictionary:
						_control(d)
				elif pkt.size() >= 4:
					cola.append([pkt.decode_s32(0), pkt.slice(4)])
		elif st == WebSocketPeer.STATE_CLOSED:
			if not abierto:
				# Nunca llegó a abrir: el servidor puede estar despertando. Se reintenta cada 3 s (unos 75 s).
				detalle = "cierre %d" % ws.get_close_code()
				if intentos < 25:
					if proximo == 0:
						proximo = Time.get_ticks_msec() + 3000
					elif Time.get_ticks_msec() >= proximo:
						proximo = 0
						intentos += 1
						_conectar()
					return
				estado = MultiplayerPeer.CONNECTION_DISCONNECTED
				relay_error.emit("mp_err_conn")
				return
			var estaba = estado
			estado = MultiplayerPeer.CONNECTION_DISCONNECTED
			if servidor:
				relay_error.emit("mp_err_conn")
			elif estaba == MultiplayerPeer.CONNECTION_CONNECTED:
				peer_disconnected.emit(1)

	func _control(d: Dictionary) -> void:
		match str(d.get("op", "")):
			"hosted":
				relay_codigo.emit(str(d.get("code", "")))
			"joined":
				mi_id = int(d.get("id", 0))
				estado = MultiplayerPeer.CONNECTION_CONNECTED
				peer_connected.emit(1)
			"err":
				relay_error.emit(str(d.get("m", "mp_err_conn")))
				estado = MultiplayerPeer.CONNECTION_DISCONNECTED
				ws.close()
			"peer_in":
				ips[int(d.get("id", 0))] = str(d.get("ip", ""))
				peer_connected.emit(int(d.get("id", 0)))
			"peer_out":
				peer_disconnected.emit(int(d.get("id", 0)))

	func _get_packet_script() -> PackedByteArray:
		if cola.is_empty():
			return PackedByteArray()
		return cola.pop_front()[1]

	func _get_packet_peer() -> int:
		if cola.is_empty():
			return 0
		return cola[0][0]

	func _get_available_packet_count() -> int:
		return cola.size()

	func _get_max_packet_size() -> int:
		return 1 << 24

	func _put_packet_script(p_buffer: PackedByteArray) -> Error:
		if estado == MultiplayerPeer.CONNECTION_DISCONNECTED or ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
			return ERR_UNCONFIGURED
		var trama = PackedByteArray()
		trama.resize(4)
		trama.encode_s32(0, objetivo if servidor else 1)
		trama.append_array(p_buffer)
		return ws.send(trama, WebSocketPeer.WRITE_MODE_BINARY)

	func _set_target_peer(p_peer: int) -> void:
		objetivo = p_peer

	func _get_packet_mode() -> MultiplayerPeer.TransferMode:
		return MultiplayerPeer.TRANSFER_MODE_RELIABLE

	func _get_packet_channel() -> int:
		return 0

	func _set_transfer_channel(p_channel: int) -> void:
		canal = p_channel

	func _get_transfer_channel() -> int:
		return canal

	func _set_transfer_mode(p_mode: MultiplayerPeer.TransferMode) -> void:
		modo = p_mode

	func _get_transfer_mode() -> MultiplayerPeer.TransferMode:
		return modo

	func _set_refuse_new_connections(p_enable: bool) -> void:
		rechazar = p_enable

	func _is_refusing_new_connections() -> bool:
		return rechazar

	func _is_server() -> bool:
		return servidor

	func _is_server_relay_supported() -> bool:
		return true

	func _close() -> void:
		if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			ws.close()
		estado = MultiplayerPeer.CONNECTION_DISCONNECTED

	func _disconnect_peer(p_peer: int, p_force: bool) -> void:
		if servidor and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			ws.send_text(JSON.stringify({"op": "kick", "id": p_peer}))

	func _get_unique_id() -> int:
		return mi_id

	func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
		return estado



var mp: Dictionary = {}
var mp_en_lobby = false
var mp_firma = ""
var mp_nombres_vistos: Array = []
var mp_codigos_mostrados: Dictionary = {}
var mp_campo_codigo: LineEdit
var mp_lbl_estado: Label
var mp_hilo: Thread
var mp_sync_activo = false
var mp_token = 0
var mp_intento = 0
var mp_tick = 0
var mp_nivel_enviado = -1
var mp_congelado = false
var mp_fantasmas = {}
var mp_lbl_rank: Label
var mp_filas: Control
var mp_capa_resultados: CanvasLayer
var mp_capa_espectador: CanvasLayer
var mp_lbl_espectador: Label
var mp_arena: Control
var mp_puntos = {}
var mp_hud_t = 0.0


func mp_nuevo_dic() -> Dictionary:
	return {
		"activo": false, "host": false, "dentro": false, "conectando": false,
		"modo": "race", "max": 4, "meta": 10, "lider": 1,
		"nombres": {}, "ips": {}, "baneados": [],
		"cod_lan": "", "cod_net": "", "buscando": false,
		"en_carrera": false, "espectando": false, "semilla": 0,
		"progreso": {}, "pos": {}, "intentos": {}, "pvp": false, "equipos": {}, "hp": {}, "vivo": {}, "kills": {}, "muertes": {}, "llegada": [], "t0": 0,
		"dispositivo": "pc", "aviso": "",
	}


# Un solo diccionario guardado en Engine: sobrevive cuando la escena se recarga (volver a la sala)
func mp_cargar_estado():
	if Engine.has_meta("mp"):
		mp = Engine.get_meta("mp")
	else:
		mp = mp_nuevo_dic()
		Engine.set_meta("mp", mp)


func mp_reiniciar(aviso := ""):
	var dispositivo = mp.get("dispositivo", "pc")
	mp = mp_nuevo_dic()
	mp.dispositivo = dispositivo
	mp.aviso = aviso
	Engine.set_meta("mp", mp)


func mp_preparar():
	if not multiplayer.peer_connected.is_connected(_mp_peer_conectado):
		multiplayer.peer_connected.connect(_mp_peer_conectado)
		multiplayer.peer_disconnected.connect(_mp_peer_desconectado)
		multiplayer.connected_to_server.connect(_mp_conectado)
		multiplayer.connection_failed.connect(_mp_fallo)
		multiplayer.server_disconnected.connect(_mp_servidor_cayo)
	if mp.aviso != "":
		mp_aviso_menu(mp.aviso)
		mp.aviso = ""
	# Volvemos de una carrera: otra vez a la sala
	if mp.activo and mp.dentro:
		if mp.host:
			mp_bucle_sync()
		mp_mostrar_lobby()


func _exit_tree():
	if mp_hilo != null and mp_hilo.is_started():
		mp_hilo.wait_to_finish()


func mp_aviso_menu(texto: String):
	if not is_instance_valid(menu_capa):
		return
	var aviso = Label.new()
	aviso.text = texto
	aviso.add_theme_font_size_override("font_size", 28)
	aviso.modulate = Color(1, 0.4, 0.4)
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso.position = Vector2(0, 585)
	aviso.size = Vector2(1152, 40)
	menu_capa.add_child(aviso)
	await get_tree().create_timer(3.5).timeout
	if is_instance_valid(aviso):
		aviso.queue_free()


# ---------- Códigos de sala ----------
func mp_codificar_ip(ip: String) -> String:
	var partes = ip.split(".")
	if partes.size() != 4:
		return ""
	var n = 0
	for p in partes:
		if not p.is_valid_int() or int(p) < 0 or int(p) > 255:
			return ""
		n = (n << 8) | int(p)
	var s = ""
	var suma = 0
	for i in range(7):
		var v = (n >> (5 * (6 - i))) & 31
		s += ALFABETO_COD[v]
		suma += v * (i + 1)
	s += ALFABETO_COD[suma % 32]
	return s.substr(0, 4) + "-" + s.substr(4, 4)


func mp_decodificar(texto: String) -> String:
	var limpio = texto.strip_edges().to_upper().replace("-", "").replace(" ", "")
	if limpio.length() != 8:
		return ""
	var n = 0
	var suma = 0
	for i in range(7):
		var v = ALFABETO_COD.find(limpio[i])
		if v < 0:
			return ""
		n = (n << 5) | v
		suma += v * (i + 1)
	var c = ALFABETO_COD.find(limpio[7])
	if c < 0 or c != suma % 32 or (n >> 32) != 0:
		return ""
	return "%d.%d.%d.%d" % [(n >> 24) & 255, (n >> 16) & 255, (n >> 8) & 255, n & 255]


# Devuelve [ip, puerto] o [] si no es válido. También acepta "192.168.1.5" o "192.168.1.5:24680" (para pruebas)
func mp_resolver(texto: String) -> Array:
	var tx = texto.strip_edges()
	if tx.count(".") == 3:
		var partes = tx.split(":")
		var ip = partes[0]
		if mp_codificar_ip(ip) == "":
			return []
		var puerto = PUERTO_MP
		if partes.size() > 1 and partes[1].is_valid_int():
			puerto = int(partes[1])
		return [ip, puerto]
	var ip2 = mp_decodificar(tx)
	if ip2 == "":
		return []
	return [ip2, PUERTO_MP]


func mp_ip_local() -> String:
	var otra = ""
	for ip in IP.get_local_addresses():
		if ip.count(".") != 3 or ip.begins_with("127.") or ip.begins_with("169.254."):
			continue
		if ip.begins_with("192.168.") or ip.begins_with("10."):
			return ip
		if otra == "":
			otra = ip
	return otra


func mp_es_privada(ip: String) -> bool:
	if ip.begins_with("10.") or ip.begins_with("192.168.") or ip.begins_with("127.") or ip.begins_with("169.254."):
		return true
	var p = ip.split(".")
	return p.size() == 4 and int(p[0]) == 172 and int(p[1]) >= 16 and int(p[1]) <= 31


# Intenta abrir el puerto en el router (UPnP) para tener un código que funcione por internet
func mp_buscar_upnp():
	mp.buscando = true
	mp_hilo = Thread.new()
	mp_hilo.start(_mp_upnp_trabajo)


func _mp_upnp_trabajo():
	var ext = ""
	var upnp = UPNP.new()
	if upnp.discover(2000, 2, "InternetGatewayDevice") == UPNP.UPNP_RESULT_SUCCESS:
		var gw = upnp.get_gateway()
		if gw != null and gw.is_valid_gateway():
			if upnp.add_port_mapping(PUERTO_MP, PUERTO_MP, "The Blue Door", "UDP") == UPNP.UPNP_RESULT_SUCCESS:
				ext = upnp.query_external_address()
	_mp_upnp_listo.call_deferred(ext)


func _mp_upnp_listo(ext: String):
	if mp_hilo != null:
		mp_hilo.wait_to_finish()
		mp_hilo = null
	mp.buscando = false
	if mp.activo and mp.host and ext != "" and not mp_es_privada(ext):
		mp.cod_net = mp_codificar_ip(ext)
	mp_difundir()


func mp_mi_nombre() -> String:
	return nombre_usuario if nombre_usuario != "" else "Player"


func mp_nombre_unico(n: String) -> String:
	var base = n.strip_edges().left(10)
	if base == "":
		base = "Player"
	var nombre = base
	var k = 2
	while nombre in mp.nombres.values():
		nombre = base.left(8) + str(k)
		k += 1
	return nombre


func mp_color(id) -> Color:
	var ids = mp.nombres.keys()
	ids.sort()
	return COLORES_MP[maxi(ids.find(id), 0) % 4]


# ---------- Pantallas del menú ----------
# MULTIJUGADOR: primero ¿en qué juegas?, luego CREAR SALA / ENTRAR A SALA
func _on_multijugador_pulsado():
	entradas_mods_seguidas = 0  # entrar a otra pantalla rompe la racha de entradas a Mods
	mp_despertar_relay()
	limpiar_menu()
	mp_en_lobby = false
	crear_etiqueta_menu(t("which_device"), 56, Color(0, 0.6, 1))
	var boton_pc = crear_boton_menu("PC")
	boton_pc.pressed.connect(mp_elegir_dispositivo.bind("pc"))
	var boton_laptop = crear_boton_menu("LAPTOP")
	boton_laptop.pressed.connect(mp_elegir_dispositivo.bind("laptop"))
	var boton_tel = crear_boton_menu(t("phone"))
	boton_tel.pressed.connect(mp_elegir_dispositivo.bind("telefono"))
	crear_flecha_volver(mostrar_pantalla_principal)
	boton_pc.grab_focus.call_deferred()


func mp_elegir_dispositivo(dispositivo: String):
	mp.dispositivo = dispositivo
	mp_menu_principal()


func mp_menu_principal():
	limpiar_menu()
	mp_en_lobby = false
	crear_etiqueta_menu(t("multiplayer"), 56, Color(0, 0.6, 1))
	crear_etiqueta_menu(t("mp_cross"), 22, Color(0.6, 0.6, 0.6))
	var crear = crear_boton_menu(t("mp_create"))
	crear.pressed.connect(_transicionar_menu.bind(mp_crear_sala, crear))
	var entrar = crear_boton_menu(t("mp_join"))
	entrar.pressed.connect(mp_pantalla_unirse)
	crear_flecha_volver(_on_multijugador_pulsado)
	crear.grab_focus.call_deferred()


func mp_pantalla_unirse(error := ""):
	limpiar_menu()
	mp_en_lobby = false
	crear_etiqueta_menu(t("mp_join"), 56, Color(0, 0.6, 1))
	crear_etiqueta_menu(t("mp_enter_code"), 26, Color(0.6, 0.6, 0.6))
	mp_campo_codigo = LineEdit.new()
	mp_campo_codigo.placeholder_text = "XXXX-XXXX"
	mp_campo_codigo.max_length = 21
	mp_campo_codigo.alignment = HORIZONTAL_ALIGNMENT_CENTER
	mp_campo_codigo.custom_minimum_size = Vector2(440, 70)
	mp_campo_codigo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mp_campo_codigo.add_theme_font_size_override("font_size", 44)
	mp_campo_codigo.text_submitted.connect(func(_t): mp_pulsar_unirse())
	menu_caja.add_child(mp_campo_codigo)
	mp_lbl_estado = crear_etiqueta_menu(error, 26, Color(1, 0.4, 0.4))
	var unirse = crear_boton_menu(t("mp_join_btn"))
	unirse.pressed.connect(mp_pulsar_unirse)
	crear_flecha_volver(mp_volver_de_unirse)
	mp_campo_codigo.grab_focus.call_deferred()


func mp_volver_de_unirse():
	if mp.conectando:
		mp_cerrar_conexion()
		mp_reiniciar()
	mp_menu_principal()


func mp_pulsar_unirse():
	if mp.conectando:
		return
	mp_unirse(mp_campo_codigo.text)


func mp_set_estado(texto: String, color: Color):
	if mp_lbl_estado != null and is_instance_valid(mp_lbl_estado):
		mp_lbl_estado.text = texto
		mp_lbl_estado.modulate = color


# ---------- Crear / unirse ----------
func mp_crear_sala():
	var peer
	if url_relay != "":
		peer = RelayPeer.new()
		if peer.iniciar_host(url_relay) != OK:
			mp_aviso_menu(t("mp_err_conn"))
			return
		peer.relay_codigo.connect(_mp_relay_codigo)
		peer.relay_error.connect(_mp_relay_error)
	else:
		peer = ENetMultiplayerPeer.new()
		if peer.create_server(PUERTO_MP, 4) != OK:
			mp_aviso_menu(t("mp_err_port"))
			return
	multiplayer.multiplayer_peer = peer
	var dispositivo = mp.dispositivo
	mp_reiniciar()
	mp.dispositivo = dispositivo
	mp.activo = true
	mp.host = true
	mp.dentro = true
	mp.lider = 1
	mp.nombres = {1: mp_nombre_unico(mp_mi_nombre())}
	if url_relay != "":
		mp.buscando = true  # hasta que el relay entregue el código
	else:
		var ip = mp_ip_local()
		mp.cod_lan = mp_codificar_ip(ip) if ip != "" else ""
		mp_buscar_upnp()
	mp_bucle_sync()
	mp_mostrar_lobby()
	if url_relay != "":
		await get_tree().create_timer(90.0).timeout
		if mp.activo and mp.host and mp.cod_net == "":
			mp_cerrar_y_menu(t("mp_err_conn"))


func _mp_relay_codigo(codigo: String):
	mp.cod_net = codigo
	mp.cod_lan = ""
	mp.buscando = false
	mp_difundir()


func _mp_relay_error(clave: String):
	var texto = t(clave)
	var peer = multiplayer.multiplayer_peer
	if clave == "mp_err_conn" and peer is RelayPeer and peer.detalle != "":
		texto += " [" + peer.detalle + "]"
	if mp.host:
		mp_cerrar_y_menu(texto)
	elif mp.conectando:
		mp_fallo_union(texto)


# Despierta el servidor gratis (se duerme si nadie lo usa) en cuanto entras a Multijugador
func mp_despertar_relay():
	if url_relay == "":
		return
	var http = HTTPRequest.new()
	add_child(http)
	http.timeout = 90
	http.request_completed.connect(func(_a, _b, _c, _d): http.queue_free())
	http.request(url_relay.replace("wss://", "https://").replace("ws://", "http://"))


func mp_unirse(texto: String):
	var limpio = texto.strip_edges().to_upper().replace("-", "").replace(" ", "")
	var peer
	if url_relay != "" and limpio.length() == 4:
		peer = RelayPeer.new()
		if peer.iniciar_cliente(url_relay, limpio) != OK:
			mp_set_estado(t("mp_err_conn"), Color(1, 0.4, 0.4))
			return
		peer.relay_error.connect(_mp_relay_error)
	else:
		var destino = mp_resolver(texto)
		if destino.is_empty():
			mp_set_estado(t("mp_err_code"), Color(1, 0.4, 0.4))
			return
		peer = ENetMultiplayerPeer.new()
		if peer.create_client(destino[0], destino[1]) != OK:
			mp_set_estado(t("mp_err_conn"), Color(1, 0.4, 0.4))
			return
	multiplayer.multiplayer_peer = peer
	mp.activo = true
	mp.host = false
	mp.dentro = false
	mp.conectando = true
	mp_token += 1
	var tk = mp_token
	mp_set_estado(t("mp_wake") if url_relay != "" and limpio.length() == 4 else t("mp_connecting"), Color(0.6, 0.6, 0.6))
	await get_tree().create_timer(90.0).timeout
	if mp.conectando and mp_token == tk:
		mp_fallo_union(t("mp_err_conn"))


func mp_fallo_union(mensaje: String):
	mp_cerrar_conexion()
	mp_reiniciar()
	mp_pantalla_unirse(mensaje)


func mp_cerrar_conexion():
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null


# Sale de la sala. Si eres el host, la sala se cierra para todos.
func mp_salir():
	if mp.host and mp.nombres.size() > 1 and multiplayer.multiplayer_peer != null:
		mp_sala_cerrada.rpc()
		await get_tree().create_timer(0.4).timeout
	mp_cerrar_y_menu()


func mp_cerrar_y_menu(aviso := ""):
	mp_cerrar_conexion()
	mp_reiniciar(aviso)
	partida_en_curso = false
	_volver_al_menu()


func _mp_conectado():
	mp_set_estado(t("mp_connecting"), Color(0.6, 0.6, 0.6))
	mp_hola.rpc_id(1, mp_mi_nombre(), VERSION_MP)


func _mp_fallo():
	if mp.conectando:
		mp_fallo_union(t("mp_err_conn"))


func _mp_servidor_cayo():
	if mp.activo and not mp.host:
		mp_cerrar_y_menu(t("mp_room_closed"))


func _mp_peer_conectado(id):
	if not mp.host:
		return
	var ip = ""
	var peer = multiplayer.multiplayer_peer
	if peer is ENetMultiplayerPeer:
		var pp = peer.get_peer(id)
		if pp != null:
			ip = pp.get_remote_address()
	elif peer is RelayPeer:
		ip = peer.ips.get(id, "")
	mp.ips[id] = ip
	if ip != "" and mp.baneados.has(ip):
		mp_rechazar(id, "mp_err_banned")
		return
	# Si en 6 segundos no se presenta, se desconecta
	await get_tree().create_timer(6.0).timeout
	if mp.host and not mp.nombres.has(id) and multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.disconnect_peer(id)


func _mp_peer_desconectado(id):
	if not mp.host:
		return
	mp.nombres.erase(id)
	mp.ips.erase(id)
	mp.pos.erase(id)
	mp.progreso.erase(id)
	if mp.lider == id:
		mp.lider = 1
	mp_difundir()
	if mp.en_carrera:
		mp_revisar_fin()


func mp_rechazar(id: int, clave: String):
	mp_rechazo.rpc_id(id, clave)
	await get_tree().create_timer(0.4).timeout
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.disconnect_peer(id)


# ---------- Mensajes de red (lobby) ----------
@rpc("any_peer", "call_remote", "reliable")
func mp_hola(nombre: String, version: String):
	if not mp.host:
		return
	var id = multiplayer.get_remote_sender_id()
	if mp.nombres.has(id):
		return
	if version != VERSION_MP:
		mp_rechazar(id, "mp_err_version")
	elif mp.en_carrera:
		mp_rechazar(id, "mp_err_started")
	elif mp.nombres.size() >= mp.max:
		mp_rechazar(id, "mp_err_full")
	else:
		mp.nombres[id] = mp_nombre_unico(nombre)
		mp_difundir()


@rpc("authority", "call_remote", "reliable")
func mp_rechazo(clave: String):
	mp_fallo_union(t(clave))


func mp_estado_dic() -> Dictionary:
	return {"nom": mp.nombres, "lid": mp.lider, "mod": mp.modo, "mx": mp.max, "meta": mp.meta,
		"lan": mp.cod_lan, "net": mp.cod_net, "bus": mp.buscando}


func mp_difundir():
	if not mp.host or multiplayer.multiplayer_peer == null:
		return
	mp_estado.rpc(mp_estado_dic())
	mp_refrescar_lobby()


@rpc("authority", "call_remote", "reliable")
func mp_estado(d: Dictionary):
	mp.nombres = d.nom
	mp.lider = d.lid
	mp.modo = d.mod
	mp.max = d.mx
	mp.meta = d.meta
	mp.cod_lan = d.lan
	mp.cod_net = d.net
	mp.buscando = d.bus
	var primera = not mp.dentro
	mp.dentro = true
	mp.conectando = false
	if primera:
		mp_mostrar_lobby()
	else:
		mp_refrescar_lobby()


# El host reenvía el estado cada poco (así nadie se queda desactualizado, por ejemplo al volver de una carrera)
func mp_bucle_sync():
	if mp_sync_activo:
		return
	mp_sync_activo = true
	while mp.activo and mp.host:
		await get_tree().create_timer(1.5).timeout
		if mp.activo and mp.host and multiplayer.multiplayer_peer != null and mp.nombres.size() > 1:
			mp_estado.rpc(mp_estado_dic())
	mp_sync_activo = false


# Acciones del líder: se piden al host, que comprueba que quien lo pide es el líder
@rpc("any_peer", "call_remote", "reliable")
func mp_pedir(accion: String, arg):
	if mp.host:
		mp_procesar(multiplayer.get_remote_sender_id(), accion, arg)


func mp_accion(accion: String, arg = 0):
	if mp.host:
		mp_procesar(1, accion, arg)
	else:
		mp_pedir.rpc_id(1, accion, arg)


func mp_procesar(emisor: int, accion: String, arg):
	if emisor != mp.lider:
		return
	match accion:
		"expulsar", "banear":
			var id = int(arg)
			if id == 1 or id == emisor or not mp.nombres.has(id):
				return
			if id < 0:  # un bot: simplemente se quita
				mp.nombres.erase(id)
				mp_difundir()
				return
			if accion == "banear":
				var ip = mp.ips.get(id, "")
				if ip != "" and not mp.baneados.has(ip):
					mp.baneados.append(ip)
			mp_expulsado.rpc_id(id, "mp_banned_msg" if accion == "banear" else "mp_kicked")
			await get_tree().create_timer(0.4).timeout
			if multiplayer.multiplayer_peer != null:
				multiplayer.multiplayer_peer.disconnect_peer(id)
		"lider":
			if mp.nombres.has(int(arg)) and int(arg) > 0:
				mp.lider = int(arg)
				mp_difundir()
		"max":
			var n = clampi(mp.max + int(arg), 2, 4)
			if n >= mp.nombres.size():
				mp.max = n
				mp_difundir()
		"meta":
			var i = clampi(META_OPCIONES.find(mp.meta) + int(arg), 0, META_OPCIONES.size() - 1)
			mp.meta = META_OPCIONES[i]
			mp_difundir()
		"modo":
			var nuevo = str(arg)
			if nuevo == "race":
				mp.modo = "race"
				mp_difundir()
			elif PVP_JUGADORES.has(nuevo) and mp.nombres.size() <= PVP_JUGADORES[nuevo]:
				mp.modo = nuevo
				mp.max = PVP_JUGADORES[nuevo]
				mp_difundir()
		"iniciar":
			if mp.en_carrera:
				return
			if mp.modo == "race":
				if mp.nombres.size() >= 2:
					mp_empezar.rpc(randi(), mp.meta)
			elif mp.nombres.size() == PVP_JUGADORES.get(mp.modo, 2):
				pvp_empezar.rpc(randi(), mp.modo, pvp_calcular_equipos(mp.modo))
		"terminar":
			if mp.en_carrera:
				mp_terminar_carrera()


@rpc("authority", "call_remote", "reliable")
func mp_expulsado(clave: String):
	mp_cerrar_y_menu(t(clave))


@rpc("authority", "call_remote", "reliable")
func mp_sala_cerrada():
	mp_cerrar_y_menu(t("mp_room_closed"))


# ---------- Pantalla de la sala ----------
func mp_mostrar_lobby():
	mp_en_lobby = true
	mp_firma = ""
	mp_nombres_vistos = [multiplayer.get_unique_id()]
	mp_codigos_mostrados.clear()
	mp_refrescar_lobby()


func mp_refrescar_lobby():
	if not mp_en_lobby or not is_instance_valid(menu_capa):
		return
	var firma = str([mp.nombres, mp.lider, mp.modo, mp.max, mp.meta, mp.cod_lan, mp.cod_net, mp.buscando])
	if firma == mp_firma:
		return
	mp_firma = firma
	limpiar_menu()
	menu_caja.add_theme_constant_override("separation", 6)
	var yo = multiplayer.get_unique_id()
	var soy_lider = mp.lider == yo
	var azul = Color(0, 0.6, 1)
	var gris = Color(0.6, 0.6, 0.6)

	crear_etiqueta_menu(t("mp_room"), 44, azul)

	# Estado de conexión y código.
	# No se dibuja ningún icono Wi-Fi aquí: solo «Connecting» y el código.
	# El código entra con una ola de caracteres de izquierda a derecha.
	var codigo_visible := ""
	var etiqueta_codigo := ""
	if str(mp.cod_net) != "":
		codigo_visible = str(mp.cod_net)
		etiqueta_codigo = str(t("mp_code_net"))
	elif str(mp.cod_lan) != "":
		codigo_visible = str(mp.cod_lan)
		etiqueta_codigo = str(t("mp_code_lan"))

	var fila_estado = HBoxContainer.new()
	fila_estado.alignment = BoxContainer.ALIGNMENT_CENTER
	fila_estado.add_theme_constant_override("separation", 12)
	menu_caja.add_child(fila_estado)

	var conectando = Label.new()
	conectando.text = t("mp_connecting")
	conectando.add_theme_font_size_override("font_size", 20)
	conectando.modulate = gris
	fila_estado.add_child(conectando)

	if codigo_visible != "":
		var texto_ola = WaveCodeText.new()
		fila_estado.add_child(texto_ola)
		var clave_codigo = etiqueta_codigo + ":" + codigo_visible
		var animar_codigo := not mp_codigos_mostrados.has(clave_codigo)
		mp_codigos_mostrados[clave_codigo] = true
		texto_ola.establecer_codigo(codigo_visible, animar_codigo)
	elif not mp.buscando:
		crear_etiqueta_menu(t("mp_no_net"), 22, Color(1, 0.4, 0.4))

	# Detectar los IDs que aparecieron desde la última actualización.
	var ids = mp.nombres.keys()
	ids.sort()
	var jugadores_nuevos: Array = []
	for id in ids:
		if not mp_nombres_vistos.has(id):
			jugadores_nuevos.append(id)
			mp_nombres_vistos.append(id)
	crear_etiqueta_menu(t("mp_players") % [ids.size(), mp.max], 26, gris)
	for id in ids:
		var fila = HBoxContainer.new()
		fila.alignment = BoxContainer.ALIGNMENT_CENTER
		fila.add_theme_constant_override("separation", 8)
		menu_caja.add_child(fila)
		var nom = Label.new()
		nom.text = str(mp.nombres[id]) + ("  (" + t("mp_you") + ")" if id == yo else "")
		nom.add_theme_font_size_override("font_size", 28)
		nom.modulate = mp_color(id)
		# Centrar el texto dentro del espacio reservado para el nombre.
		# Así el efecto visual coincide con el centro del texto, no con su borde izquierdo.
		nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nom.custom_minimum_size = Vector2(300, 0)
		fila.add_child(nom)
		if jugadores_nuevos.has(id):
			_mp_animar_entrada_jugador.call_deferred(nom, fila, id)
		var marca = Label.new()
		marca.text = t("mp_leader") if id == mp.lider else ""
		marca.add_theme_font_size_override("font_size", 22)
		marca.modulate = Color(1, 0.84, 0)
		marca.custom_minimum_size = Vector2(90, 0)
		fila.add_child(marca)
		if soy_lider and id != yo:
			var b1 = crear_boton_en(fila, t("mp_make_leader"), 100, 38, 17)
			b1.pressed.connect(mp_accion.bind("lider", id))
			if id != 1:
				var b2 = crear_boton_en(fila, t("mp_kick"), 110, 38, 17)
				b2.pressed.connect(mp_accion.bind("expulsar", id))
				var b3 = crear_boton_en(fila, t("mp_ban"), 100, 38, 17)
				b3.pressed.connect(mp_accion.bind("banear", id))

	# Modo: RACE o PVP (1v1, 2v2, 1v1v1)
	var fila_m = HBoxContainer.new()
	fila_m.alignment = BoxContainer.ALIGNMENT_CENTER
	fila_m.add_theme_constant_override("separation", 8)
	menu_caja.add_child(fila_m)
	var lm = Label.new()
	lm.text = t("mp_mode")
	lm.add_theme_font_size_override("font_size", 24)
	fila_m.add_child(lm)
	for m in ["race", "1v1", "2v2", "1v1v1", "1v1v1v1"]:
		if m == "1v1":
			var lp = Label.new()
			lp.text = "PVP"
			lp.add_theme_font_size_override("font_size", 22)
			lp.modulate = Color(1, 0.5, 0.5)
			fila_m.add_child(lp)
		var bm = crear_boton_en(fila_m, "RACE" if m == "race" else m, 110 if m == "race" else (130 if m == "1v1v1v1" else 90), 44, 22)
		bm.disabled = mp.modo == m or not soy_lider
		if mp.modo == m:
			bm.modulate = Color(1, 0.84, 0)
		bm.pressed.connect(mp_accion.bind("modo", m))

	var es_pvp = mp.modo != "race"
	var necesarios = PVP_JUGADORES.get(mp.modo, 2)
	if es_pvp:
		crear_etiqueta_menu(t("mp_fixed") % necesarios, 24, gris)
	else:
		# Niveles de la carrera y máximo de jugadores
		var fila_o = HBoxContainer.new()
		fila_o.alignment = BoxContainer.ALIGNMENT_CENTER
		fila_o.add_theme_constant_override("separation", 8)
		menu_caja.add_child(fila_o)
		mp_selector(fila_o, t("mp_levels"), str(mp.meta), soy_lider, "meta")
		var sep = Control.new()
		sep.custom_minimum_size = Vector2(30, 0)
		fila_o.add_child(sep)
		mp_selector(fila_o, t("mp_max"), str(mp.max), soy_lider, "max")

	# Iniciar
	var listo = ids.size() == necesarios if es_pvp else ids.size() >= 2
	if soy_lider:
		var ini = crear_boton_en(menu_caja, t("mp_start"), 300, 60, 32)
		ini.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ini.disabled = not listo
		ini.pressed.connect(mp_accion.bind("iniciar", 0))
		if not listo:
			crear_etiqueta_menu(t("mp_need_n") % necesarios if es_pvp else t("mp_need_players"), 20, gris)
	else:
		crear_etiqueta_menu(t("mp_wait_leader"), 26, gris)
	if tiene_consola():
		var bz = crear_boton_en(menu_caja, "Z  " + t("console"), 200, 40, 20)
		bz.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		bz.pressed.connect(abrir_consola)
	var volver = crear_flecha_volver(mp_salir)
	volver.grab_focus.call_deferred()


func _mp_animar_entrada_jugador(nombre_label: Label, fila: HBoxContainer, id):
	if not is_instance_valid(nombre_label) or not is_instance_valid(fila):
		return
	await get_tree().process_frame
	if not is_instance_valid(nombre_label) or not is_instance_valid(fila):
		return
	nombre_label.pivot_offset = nombre_label.size * 0.5
	nombre_label.scale = Vector2(0.72, 0.72)

	# Pequeña explosión de partículas usando el color asignado al jugador.
	var particulas = CPUParticles2D.new()
	particulas.position = nombre_label.position + nombre_label.size * 0.5
	particulas.emitting = false
	particulas.one_shot = true
	particulas.amount = 18
	particulas.lifetime = 0.65
	particulas.explosiveness = 1.0
	particulas.direction = Vector2.UP
	particulas.spread = 180.0
	particulas.initial_velocity_min = 45.0
	particulas.initial_velocity_max = 115.0
	particulas.gravity = Vector2(0, 95)
	particulas.scale_amount_min = 2.0
	particulas.scale_amount_max = 4.0
	particulas.color = mp_color(id)
	fila.add_child(particulas)
	particulas.emitting = true
	particulas.finished.connect(func():
		if is_instance_valid(particulas):
			particulas.queue_free()
	)

	var pop = create_tween()
	pop.set_parallel(false)
	pop.tween_property(nombre_label, "scale", Vector2(1.28, 1.28), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(nombre_label, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func mp_selector(fila: HBoxContainer, titulo: String, valor: String, activo: bool, accion: String):
	var l = Label.new()
	l.text = titulo
	l.add_theme_font_size_override("font_size", 24)
	fila.add_child(l)
	var menos = crear_boton_en(fila, "-", 44, 44, 26)
	menos.disabled = not activo
	menos.pressed.connect(mp_accion.bind(accion, -1))
	var v = Label.new()
	v.text = valor
	v.add_theme_font_size_override("font_size", 30)
	v.custom_minimum_size = Vector2(44, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fila.add_child(v)
	var mas = crear_boton_en(fila, "+", 44, 44, 26)
	mas.disabled = not activo
	mas.pressed.connect(mp_accion.bind(accion, 1))


# ==========================================
# MODO PVP (1v1, 2v2 y 1v1v1)
# ==========================================
# Arena blanca con obstáculos para cubrirse (igual para todos: misma semilla, simétrica).
# Cada jugador manda sobre su propia vida (100 HP): el daño baja según la distancia del disparo
# (más cerca = más daño). Al perder una vida reapareces a los 10 s. Con 3 vidas perdidas la partida termina.
# Gana: en 1v1 el que tiene más vida; con más jugadores el equipo o jugador con más kills.
const PVP_VIDAS = 3
const PVP_HP = 100
const PVP_RESPAWN = 3
const PVP_VEL_BALA = 760.0
const PVP_ALCANCE = 760.0
const PVP_CADENCIA = 0.4
const PVP_CERCA = 150.0       # teléfono: por debajo de esta distancia el aimbot dispara solo
const PVP_LEJOS = 900.0       # teléfono: el aimbot apunta al rival más cercano dentro de este alcance
const PVP_JUGADORES = {"1v1": 2, "2v2": 4, "1v1v1": 3, "1v1v1v1": 4}

var pvp_hp = PVP_HP
var pvp_vivo = true
var pvp_inv = 0.0
var pvp_cd = 0.0
var pvp_serial = 0
var pvp_balas: Array = []
var pvp_obstaculos: Array = []
var pvp_fin_enviado = false
var pvp_caido = false           # derribado: 10 s para que un compañero te reanime (F) o pierdes la vida
var pvp_reanim_t = 0.0
var pvp_pista = false
const PVP_CAIDO_T = 10.0
const PTS_ACIERTO = 10    # cada disparo que da en un rival
const PTS_TUMBAR = 50
const PTS_MATAR = 200     # rematar al tumbado (o matar directo en modos sin tumbados)
const PTS_DESANGRADO = 150  # el tumbado muere solo al acabarse el tiempo
const PVP_REANIMAR_T = 1.2
const PVP_REANIMAR_DIST = 90.0
var pvp_lbl_centro: Label
var pvp_barra: ColorRect
var pvp_lbl_hp: Label


func pvp_es_equipo(a, b) -> bool:
	return mp.equipos.get(a, -1) == mp.equipos.get(b, -2)


func pvp_color(id) -> Color:
	return COLORES_MP[int(mp.equipos.get(id, 0)) % 4]


# Equipos y puntos de aparición (los calcula el host al iniciar)
func pvp_calcular_equipos(modo: String) -> Dictionary:
	var ids = mp.nombres.keys()
	ids.sort()
	var eq = {}
	for i in range(ids.size()):
		eq[ids[i]] = i if modo == "1v1v1" else (i % 2 if modo == "2v2" else i)
	return eq


func pvp_punto(id) -> Vector2:
	var eq = int(mp.equipos.get(id, 0))
	var ids = mp.nombres.keys()
	ids.sort()
	var compañeros = []
	for i in ids:
		if int(mp.equipos.get(i, 0)) == eq:
			compañeros.append(i)
	var slot = compañeros.find(id)
	var dos = compañeros.size() > 1
	match eq:
		0:
			return Vector2(96, (224 if slot == 0 else 416) if dos else 320)
		1:
			return Vector2(1056, (224 if slot == 0 else 416) if dos else 320)
		3:
			return Vector2(576, 608)
	return Vector2(576, 96)


func pvp_crear_arena(semilla: int):
	for g in ["paredes", "rojos", "dorados", "negros", "linternas", "slimes", "pasas", "flechas", "pvp_nodos"]:
		for n in get_tree().get_nodes_in_group(g):
			n.queue_free()
	reiniciar_slime()
	reiniciar_armas()
	pvp_obstaculos = []
	# Zona blanca
	var suelo = ColorRect.new()
	suelo.color = Color(0.93, 0.93, 0.97)
	suelo.size = Vector2(columnas * tamaño_bloque, filas * tamaño_bloque)
	suelo.z_index = -50
	suelo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	suelo.add_to_group("pvp_nodos")
	add_child(suelo)
	# Obstáculos: se generan en la mitad izquierda y se reflejan a la derecha (arena justa)
	var rng = RandomNumberGenerator.new()
	rng.seed = semilla
	var ocupadas = {}
	var intentos = 0
	var colocados = 0
	while colocados < 6 and intentos < 80:
		intentos += 1
		var w = 1 + (rng.randi() % 2)
		var h = 1 + (rng.randi() % 2)
		if w == 2 and h == 2:
			h = 1
		var cx = 3 + (rng.randi() % (6 - w + 1))    # columnas 3 a 8
		var cy = 2 + (rng.randi() % (7 - h + 1))    # filas 2 a 8
		var libre = true
		for ix in range(cx - 1, cx + w + 1):
			for iy in range(cy - 1, cy + h + 1):
				if ocupadas.has(Vector2i(ix, iy)):
					libre = false
		if not libre:
			continue
		for ix in range(cx, cx + w):
			for iy in range(cy, cy + h):
				ocupadas[Vector2i(ix, iy)] = true
		colocados += 1
		pvp_poner_obstaculo(Rect2(cx * tamaño_bloque, cy * tamaño_bloque, w * tamaño_bloque, h * tamaño_bloque))
		var espejo_x = (columnas - cx - w) * tamaño_bloque
		pvp_poner_obstaculo(Rect2(espejo_x, cy * tamaño_bloque, w * tamaño_bloque, h * tamaño_bloque))


func pvp_poner_obstaculo(r: Rect2):
	pvp_obstaculos.append(r)
	var cuerpo = StaticBody2D.new()
	cuerpo.position = r.position
	var col = CollisionShape2D.new()
	var forma = RectangleShape2D.new()
	forma.size = r.size
	col.shape = forma
	col.position = r.size / 2
	cuerpo.add_child(col)
	var borde = ColorRect.new()
	borde.color = Color(0.2, 0.22, 0.35)
	borde.size = r.size
	borde.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cuerpo.add_child(borde)
	var centro = ColorRect.new()
	centro.color = Color(0.42, 0.46, 0.65)
	centro.position = Vector2(4, 4)
	centro.size = r.size - Vector2(8, 8)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cuerpo.add_child(centro)
	cuerpo.add_to_group("pvp_nodos")
	add_child(cuerpo)


# ---------- Inicio de la partida ----------
@rpc("authority", "call_local", "reliable")
func pvp_empezar(semilla: int, modo: String, equipos: Dictionary):
	mp.en_carrera = true
	mp.pvp = true
	mp.espectando = false
	mp.modo = modo
	mp.equipos = equipos
	mp.hp = {}
	mp.vivo = {}
	mp.kills = {}
	mp.muertes = {}
	mp.puntos = {}
	mp.orden_muertes = []
	mp.rematados = {}
	mp.caido = {}
	mp.pos = {}
	mp.intentos = {}
	mp.progreso = {}
	pvp_caido = false
	pvp_reanim_t = 0.0
	pvp_pista = false
	for id in mp.nombres:
		mp.hp[id] = PVP_HP
		mp.vivo[id] = true
		mp.kills[id] = 0
		mp.muertes[id] = 0
		mp.progreso[id] = 1
	pvp_fin_enviado = false
	pvp_hp = PVP_HP
	pvp_vivo = true
	pvp_inv = 0.0
	pvp_cd = 0.0
	for b in pvp_balas:
		if is_instance_valid(b["nodo"]):
			b["nodo"].queue_free()
	pvp_balas = []
	mp_en_lobby = false
	mp_congelado = false
	mp_intento = 0
	nivel_actual = 1
	corazones_max = PVP_VIDAS
	corazones = PVP_VIDAS
	tiene_dorado = false
	tiene_linterna = false
	var es_tel = mp.dispositivo == "telefono"
	dispositivo_actual = mp.dispositivo
	if is_instance_valid(mp_capa_resultados):
		mp_capa_resultados.queue_free()
	if is_instance_valid(mp_capa_espectador):
		mp_capa_espectador.queue_free()
	if is_instance_valid(menu_capa):
		menu_capa.queue_free()
	partida_en_curso = true
	pvp_crear_arena(semilla)
	# La puerta no se usa en PVP
	if puerta:
		puerta.position = Vector2(-400, -400)
	oscuridad.color = Color(1, 1, 1)
	texto_tutorial.text = ""
	texto_nivel.text = "PVP " + modo
	contenedor_corazones.visible = true
	actualizar_corazones()
	tiene_arma = true
	tiene_dash = false
	for boton in get_tree().get_nodes_in_group("botones_tactiles"):
		boton.visible = es_tel
	boton_pausa.visible = es_tel
	actualizar_arma_visual()
	actualizar_botones_accion()
	actualizar_velocidad()
	if jugador:
		jugador.position = pvp_punto(multiplayer.get_unique_id())
		jugador.visible = true
		jugador.modulate = Color(1, 1, 1, 1)
		jugador.collision_layer = 1
		jugador.collision_mask = 1
	get_tree().paused = false
	pvp_crear_hud()
	mp_cuenta_atras()


func pvp_crear_hud():
	for n in [pvp_barra, pvp_lbl_hp, pvp_lbl_centro, mp_lbl_rank, mp_filas]:
		if is_instance_valid(n):
			n.queue_free()
	var fondo = ColorRect.new()
	fondo.color = Color(0.2, 0.2, 0.2, 0.9)
	fondo.size = Vector2(220, 16)
	fondo.position = Vector2(25, 64)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_interfaz.add_child(fondo)
	pvp_barra = ColorRect.new()
	pvp_barra.color = Color(0.2, 0.9, 0.3)
	pvp_barra.size = Vector2(220, 16)
	pvp_barra.position = Vector2(25, 64)
	pvp_barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_interfaz.add_child(pvp_barra)
	pvp_lbl_hp = Label.new()
	pvp_lbl_hp.position = Vector2(252, 58)
	pvp_lbl_hp.add_theme_font_size_override("font_size", 22)
	capa_interfaz.add_child(pvp_lbl_hp)
	pvp_lbl_centro = Label.new()
	pvp_lbl_centro.add_theme_font_size_override("font_size", 56)
	pvp_lbl_centro.modulate = Color(1, 0.4, 0.4)
	pvp_lbl_centro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pvp_lbl_centro.position = Vector2(0, 250)
	pvp_lbl_centro.size = Vector2(1152, 80)
	capa_interfaz.add_child(pvp_lbl_centro)
	mp_filas = Control.new()
	mp_filas.position = Vector2(905, 8)
	mp_filas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_interfaz.add_child(mp_filas)
	pvp_actualizar_hud()


func pvp_actualizar_hud():
	if not is_instance_valid(mp_filas) or not is_instance_valid(pvp_barra):
		return
	var yo = multiplayer.get_unique_id()
	var hp = maxi(int(mp.hp.get(yo, PVP_HP)), 0)
	pvp_barra.size.x = 220.0 * hp / float(PVP_HP)
	pvp_barra.color = Color(0.2, 0.9, 0.3).lerp(Color(0.95, 0.15, 0.1), 1.0 - hp / float(PVP_HP))
	pvp_lbl_hp.text = "%d HP" % hp
	var firma = str([mp.nombres, mp.hp, mp.kills, mp.muertes, mp.caido.keys(), mp.equipos])
	if mp_filas.get_meta("firma", "") == firma:
		return
	mp_filas.set_meta("firma", firma)
	for h in mp_filas.get_children():
		h.queue_free()
	var y = 0
	var ids = mp.nombres.keys()
	ids.sort()
	for id in ids:
		if id == yo:
			continue
		var l = Label.new()
		l.text = "%s  K%d%s" % [str(mp.nombres[id]).left(8), int(mp.kills.get(id, 0)), "  (!)" if mp.caido.has(id) else ""]
		l.add_theme_font_size_override("font_size", 18)
		l.modulate = pvp_color(id)
		l.position = Vector2(0, y)
		mp_filas.add_child(l)
		var fondo = ColorRect.new()
		fondo.color = Color(0.2, 0.2, 0.2, 0.8)
		fondo.size = Vector2(150, 6)
		fondo.position = Vector2(0, y + 25)
		fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mp_filas.add_child(fondo)
		var barra = ColorRect.new()
		barra.color = pvp_color(id)
		barra.size = Vector2(150.0 * clampf(float(mp.hp.get(id, PVP_HP)) / PVP_HP, 0.0, 1.0), 6)
		barra.position = Vector2(0, y + 25)
		barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mp_filas.add_child(barra)
		for v in range(PVP_VIDAS - int(mp.muertes.get(id, 0))):
			var pip = ColorRect.new()
			pip.color = Color(1, 0.2, 0.2)
			pip.size = Vector2(8, 8)
			pip.position = Vector2(100 + v * 12, y + 5)
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mp_filas.add_child(pip)
		y += 40


# ---------- Cada fotograma ----------
# El aimbot del PVP es para laptops (opción LAPTOP del menú) y teléfonos; el PC de escritorio no lo tiene
func es_laptop() -> bool:
	return dispositivo_actual == "laptop"


func pvp_objetivo() -> Array:
	# Rival vivo más cercano: [posición, distancia] (vacío si no hay)
	var yo = multiplayer.get_unique_id()
	var mejor = []
	for id in mp.nombres:
		if id == yo or pvp_es_equipo(id, yo) or not mp.vivo.get(id, true) or mp.caido.has(id) or not mp.pos.has(id):
			continue
		var p: Vector2 = mp.pos[id]
		var d = jugador.position.distance_to(p)
		if d <= PVP_LEJOS and (mejor.is_empty() or d < mejor[1]):
			mejor = [p, d]
	return mejor


func pvp_procesar(delta):
	if jugador == null:
		return
	pvp_cd -= delta
	if pvp_inv > 0.0:
		pvp_inv -= delta
		jugador.modulate = Color(1, 1, 1, 1.0 if int(pvp_inv * 8) % 2 == 0 else 0.3)
		if pvp_inv <= 0.0:
			jugador.modulate = Color(1, 1, 1, 1)
	elif pvp_caido:
		jugador.modulate = Color(1, 0.5, 0.5, 0.6)
	var yo = multiplayer.get_unique_id()
	pvp_procesar_caidos(delta)
	var activo = pvp_vivo and not pvp_caido and not mp_congelado and pausa_capa == null
	if activo:
		var es_tel = dispositivo_actual == "telefono"
		var quiere_disparar = false
		if es_tel:
			var d = direccion_pulsada()
			if d != Vector2.ZERO:
				mirando = d.normalized()
			quiere_disparar = fuego_tactil
			# Aimbot de teléfono: de lejos SOLO apunta; de muy cerca también dispara solo
			var obj = pvp_objetivo()
			if not obj.is_empty():
				mirando = (obj[0] - jugador.position).normalized()
				if obj[1] <= PVP_CERCA:
					quiere_disparar = true
		else:
			var haz = get_global_mouse_position() - jugador.position
			if haz.length() > 4.0:
				mirando = haz.normalized()
			quiere_disparar = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
			# Aimbot solo en laptops (con batería): con el trackpad es difícil apuntar. En un PC de
			# escritorio con mouse no hay aimbot. De lejos solo apunta; de muy cerca también dispara solo
			var obj_pc = pvp_objetivo() if es_laptop() else []
			if not obj_pc.is_empty():
				mirando = (obj_pc[0] - jugador.position).normalized()
				if obj_pc[1] <= PVP_CERCA:
					quiere_disparar = true
		if arma_nodo:
			arma_nodo.rotation = mirando.angle()
			arma_nodo.scale.y = -1.0 if mirando.x < 0 else 1.0
		var rematado = pvp_tumbado_cerca(yo, jugador.position) if quiere_disparar else 0
		if rematado != 0:
			mirando = (mp_pos_de(rematado) - jugador.position).normalized()
			if pvp_cd <= 0.0:
				pvp_cd = PVP_CADENCIA * 1.2
				# Un solo tiro remata, con 1 pistola o con las dobles
				pvp_rematar.rpc(yo, rematado, PVP_CAIDO_T)
		elif quiere_disparar and pvp_cd <= 0.0:
			if accesorio_activo == "pistolas":
				# Pistolas dobles en PVP: 2 balas por disparo (cada una con 55 % del daño) y 20 % más rápido
				pvp_cd = PVP_CADENCIA * 0.8
				var lado_p = mirando.rotated(PI / 2.0) * 14.0
				for signo in [1.0, -1.0]:
					pvp_serial += 1
					var origen_p = jugador.position + mirando * 32.0 + lado_p * signo
					pvp_crear_bala(yo, pvp_serial, origen_p, mirando, 0.55)
					pvp_disparo.rpc(pvp_serial, origen_p, mirando, 0.55)
			else:
				pvp_cd = PVP_CADENCIA
				pvp_serial += 1
				var origen = jugador.position + mirando * 32.0
				pvp_crear_bala(yo, pvp_serial, origen, mirando)
				pvp_disparo.rpc(pvp_serial, origen, mirando)
	pvp_mover_balas(delta)


# Rival tumbado al alcance del remate (0 = ninguno)
func pvp_tumbado_cerca(quien, pos: Vector2) -> int:
	for id in mp.caido:
		if id != quien and not pvp_es_equipo(id, quien):
			var p = mp_pos_de(id)
			if p.x > -900 and pos.distance_to(p) <= PVP_REANIMAR_DIST:
				return id
	return 0


# Remate a quemarropa: le quita tiempo de tumbado y la kill es de quien remata
@rpc("any_peer", "call_local", "reliable")
func pvp_rematar(tirador: int, victima: int, resta: float):
	if not mp.get("pvp", false) or not mp.caido.has(victima):
		return
	if float(mp.caido[victima]["t"]) <= 0.0:
		return
	mp.rematados[victima] = true
	mp.caido[victima]["t"] = float(mp.caido[victima]["t"]) - resta
	mp.caido[victima]["por"] = tirador
	pvp_animar_remate(tirador, mp_pos_de(victima))


# El arma se acerca al tumbado, hace un fogonazo y vuelve
func pvp_animar_remate(tirador: int, destino: Vector2):
	var arma: Node2D = null
	var acc = accesorio_activo
	var desde = Vector2.ZERO
	if tirador == multiplayer.get_unique_id():
		arma = arma_nodo
		if jugador:
			desde = jugador.position
	elif mp_fantasmas.has(tirador):
		arma = mp_fantasmas[tirador].get_node_or_null("ArmaFantasma")
		acc = str(mp.get("accesorios", {}).get(tirador, ""))
		desde = mp_fantasmas[tirador].position
	if is_instance_valid(arma):
		var base = Vector2(0, 14 if acc == "pistolas" else 4)
		var tw = arma.create_tween()
		tw.tween_property(arma, "position", base + (destino - desde).normalized() * 22.0, 0.08)
		tw.tween_property(arma, "position", base, 0.16)
	var fogonazo = ColorRect.new()
	fogonazo.size = Vector2(28, 28)
	fogonazo.pivot_offset = Vector2(14, 14)
	fogonazo.position = destino - Vector2(14, 14)
	fogonazo.rotation = PI / 4.0
	fogonazo.color = Color(1, 0.75, 0.2)
	fogonazo.z_index = 6
	fogonazo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fogonazo.add_to_group("pvp_nodos")
	add_child(fogonazo)
	var fw = fogonazo.create_tween()
	fw.tween_interval(0.07)
	fw.tween_property(fogonazo, "scale", Vector2(1.8, 1.8), 0.14)
	fw.parallel().tween_property(fogonazo, "modulate:a", 0.0, 0.14)
	fw.tween_callback(fogonazo.queue_free)


@rpc("any_peer", "call_remote", "reliable")
func pvp_disparo(serial: int, origen: Vector2, dir: Vector2, mult: float = 1.0):
	if mp.get("pvp", false) and mp.en_carrera:
		pvp_crear_bala(multiplayer.get_remote_sender_id(), serial, origen, dir, mult)


func pvp_crear_bala(tirador: int, serial: int, origen: Vector2, dir: Vector2, mult: float = 1.0):
	var nodo = ColorRect.new()
	nodo.size = Vector2(12, 12)
	nodo.pivot_offset = Vector2(6, 6)
	nodo.color = pvp_color(tirador).lerp(Color(0, 0, 0), 0.25)
	nodo.position = origen - Vector2(6, 6)
	nodo.z_index = 5
	nodo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nodo.add_to_group("pvp_nodos")
	add_child(nodo)
	pvp_balas.append({"tirador": tirador, "serial": serial, "pos": origen, "origen": origen,
		"vel": dir.normalized() * PVP_VEL_BALA, "nodo": nodo, "mult": mult})


func pvp_quitar_bala(tirador: int, serial: int):
	for i in range(pvp_balas.size()):
		if pvp_balas[i]["tirador"] == tirador and pvp_balas[i]["serial"] == serial:
			if is_instance_valid(pvp_balas[i]["nodo"]):
				pvp_balas[i]["nodo"].queue_free()
			pvp_balas.remove_at(i)
			return


func pvp_mover_balas(delta):
	var yo = multiplayer.get_unique_id()
	var caja_yo = Rect2()
	if jugador:
		caja_yo = Rect2(jugador.position - Vector2(27, 27), Vector2(54, 54))
	var quitar = []
	for b in pvp_balas:
		b["pos"] += b["vel"] * delta
		b["nodo"].position = b["pos"] - Vector2(6, 6)
		var p: Vector2 = b["pos"]
		var recorrido = p.distance_to(b["origen"])
		var muere = recorrido > PVP_ALCANCE or p.x < -20 or p.y < -20 or p.x > columnas * tamaño_bloque + 20 or p.y > filas * tamaño_bloque + 20
		if not muere:
			for r in pvp_obstaculos:
				if r.has_point(p):
					muere = true
					break
		# Solo mi propio jugador decide si lo golpean a mí
		if not muere and b["tirador"] != yo and pvp_vivo and not pvp_caido and pvp_inv <= 0.0 and not pvp_es_equipo(b["tirador"], yo) and caja_yo.has_point(p):
			var t_dist = clampf(recorrido / PVP_ALCANCE, 0.0, 1.0)
			var dano = maxi(int(round(lerpf(12.0, 4.0, t_dist) * float(b.get("mult", 1.0)))), 1)  # más cerca = más daño (parejo: el aimbot lo tienen todos)
			pvp_hp = maxi(pvp_hp - dano, 0)
			pvp_impacto.rpc(b["tirador"], b["serial"], pvp_hp)
			pvp_aplicar_impacto(yo, b["tirador"], b["serial"], pvp_hp)
			return
		# Los bots los controla el host: él decide si una bala les da
		if not muere and mp.get("host", false):
			for bid in bots_sim:
				var bb: Dictionary = bots_sim[bid]
				if bid == b["tirador"] or not mp.vivo.get(bid, true) or mp.caido.has(bid) or bb.inv > 0.0 or pvp_es_equipo(b["tirador"], bid):
					continue
				if Rect2(bb.pos - Vector2(27, 27), Vector2(54, 54)).has_point(p):
					var dano_b = maxi(int(round(lerpf(12.0, 4.0, clampf(recorrido / PVP_ALCANCE, 0.0, 1.0)) * float(b.get("mult", 1.0)))), 1)
					bb.hp = maxi(int(bb.hp) - dano_b, 0)
					pvp_impacto_bot.rpc(bid, b["tirador"], b["serial"], bb.hp)
					pvp_aplicar_impacto(bid, b["tirador"], b["serial"], bb.hp)
					return
		if muere:
			quitar.append(b)
	for b in quitar:
		if is_instance_valid(b["nodo"]):
			b["nodo"].queue_free()
		pvp_balas.erase(b)


@rpc("any_peer", "call_remote", "reliable")
func pvp_impacto(tirador: int, serial: int, hp: int):
	if mp.get("pvp", false):
		pvp_aplicar_impacto(multiplayer.get_remote_sender_id(), tirador, serial, hp)


func pvp_sumar(id: int, puntos: int) -> void:
	mp.puntos[id] = int(mp.puntos.get(id, 0)) + puntos


func pvp_hay_equipos() -> bool:
	return mp.get("modo", "") == "2v2"


func pvp_aplicar_impacto(victima: int, tirador: int, serial: int, hp: int):
	if victima == multiplayer.get_unique_id():
		mostrar_flash_visual(Color(1.0, 0.16, 0.16), 0.12)
	pvp_quitar_bala(tirador, serial)
	if mp.vivo.get(victima, true) and not mp.caido.has(victima):
		pvp_sumar(tirador, PTS_ACIERTO)
		if hp <= 0 and pvp_hay_equipos():
			pvp_sumar(tirador, PTS_TUMBAR)
	mp.hp[victima] = hp
	if hp <= 0 and mp.vivo.get(victima, true) and not mp.caido.has(victima):
		if pvp_hay_equipos():
			# Con compañeros no mueres al instante: caes y tienes 10 s para que te reanimen (F)
			mp.caido[victima] = {"t": PVP_CAIDO_T, "por": tirador}
			if victima == multiplayer.get_unique_id():
				pvp_caer()
		else:
			pvp_aplicar_muerte(victima, tirador)
	pvp_actualizar_hud()


# Se pierde la vida de verdad (sin compañeros: al instante; con compañeros: al acabarse los 10 s)
func pvp_aplicar_muerte(victima: int, tirador: int):
	mp.caido.erase(victima)
	if not mp.vivo.get(victima, true):
		return
	mp.vivo[victima] = false
	mp.muertes[victima] = int(mp.muertes.get(victima, 0)) + 1
	mp.kills[tirador] = int(mp.kills.get(tirador, 0)) + 1
	var desangrado = pvp_hay_equipos() and not mp.rematados.has(victima)
	pvp_sumar(tirador, PTS_DESANGRADO if desangrado else PTS_MATAR)
	mp.rematados.erase(victima)
	if not mp.orden_muertes.has(victima):
		mp.orden_muertes.append(victima)
	if victima == multiplayer.get_unique_id():
		pvp_caido = false
		actualizar_velocidad()
		pvp_morir()
	if mp.host:
		pvp_revisar_fin()
	pvp_actualizar_hud()


@rpc("any_peer", "call_local", "reliable")
func pvp_muerte(victima: int, tirador: int):
	if mp.get("pvp", false):
		pvp_aplicar_muerte(victima, tirador)


func pvp_caer():
	pvp_caido = true
	pvp_reanim_t = 0.0
	actualizar_velocidad()
	if jugador:
		jugador.modulate = Color(1, 0.5, 0.5, 0.6)


@rpc("any_peer", "call_local", "reliable")
func pvp_reanimar(victima: int):
	if not mp.get("pvp", false) or not mp.caido.has(victima):
		return
	mp.caido.erase(victima)
	mp.hp[victima] = PVP_HP / 2
	if victima == multiplayer.get_unique_id():
		pvp_caido = false
		pvp_hp = PVP_HP / 2
		pvp_inv = 2.0
		actualizar_velocidad()
		if is_instance_valid(pvp_lbl_centro):
			pvp_lbl_centro.text = ""
	if mp.host and bots_sim.has(victima):
		bots_sim[victima].hp = PVP_HP / 2
		bots_sim[victima].inv = 2.0
	pvp_actualizar_hud()


# Cuenta atrás de los derribados (cada uno la suya; el host la de los bots) y reanimar con F
func pvp_procesar_caidos(delta):
	var yo = multiplayer.get_unique_id()
	for id in mp.caido.keys():
		var c = mp.caido[id]
		c["t"] = float(c["t"]) - delta
		if float(c["t"]) <= 0.0 and (id == yo or (mp.host and bots_sim.has(id))):
			var por = int(c["por"])
			mp.caido.erase(id)
			pvp_muerte.rpc(id, por)
	if not is_instance_valid(pvp_lbl_centro) or jugador == null:
		return
	if pvp_caido and mp.caido.has(yo):
		pvp_lbl_centro.text = t("pvp_down") % ceili(float(mp.caido[yo]["t"]))
		return
	if not pvp_vivo:
		return
	# Reanimar a un compañero derribado: mantén F a su lado (en teléfono basta con quedarte junto a él)
	var cerca = -1
	for id in mp.caido:
		if id != yo and pvp_es_equipo(id, yo) and mp.pos.has(id) and jugador.position.distance_to(mp.pos[id]) <= PVP_REANIMAR_DIST:
			cerca = id
			break
	if cerca == -1 or mp_congelado or pausa_capa != null:
		pvp_reanim_t = 0.0
		if pvp_pista:
			pvp_pista = false
			pvp_lbl_centro.text = ""
		return
	pvp_pista = true
	var apretando = Input.is_key_pressed(KEY_F) or dispositivo_actual == "telefono"
	if apretando:
		pvp_reanim_t += delta
		pvp_lbl_centro.text = t("pvp_reviving")
		if pvp_reanim_t >= PVP_REANIMAR_T:
			pvp_reanim_t = 0.0
			pvp_reanimar.rpc(cerca)
	else:
		pvp_reanim_t = 0.0
		pvp_lbl_centro.text = t("pvp_revive_hint")


# Perdiste una vida: 10 s esperando y reapareces con la vida llena
func pvp_morir():
	pvp_vivo = false
	corazones = maxi(PVP_VIDAS - int(mp.muertes.get(multiplayer.get_unique_id(), 0)), 0)
	actualizar_corazones()
	if jugador:
		jugador.visible = false
		jugador.collision_layer = 0
		jugador.set_physics_process(false)
	if corazones <= 0:
		return  # última vida: la partida termina
	for s in range(PVP_RESPAWN, 0, -1):
		if is_instance_valid(pvp_lbl_centro):
			pvp_lbl_centro.text = t("pvp_respawn") % s
		await get_tree().create_timer(1.0).timeout
		if not mp.get("pvp", false) or not mp.en_carrera:
			return
	if is_instance_valid(pvp_lbl_centro):
		pvp_lbl_centro.text = ""
	pvp_hp = PVP_HP
	pvp_vivo = true
	pvp_inv = 2.0
	mp.hp[multiplayer.get_unique_id()] = PVP_HP
	mp.vivo[multiplayer.get_unique_id()] = true
	if jugador:
		jugador.position = pvp_punto(multiplayer.get_unique_id())
		jugador.visible = true
		jugador.collision_layer = 1
		jugador.set_physics_process(true)
	pvp_revivir.rpc()
	pvp_actualizar_hud()


@rpc("any_peer", "call_remote", "reliable")
func pvp_revivir():
	var id = multiplayer.get_remote_sender_id()
	mp.hp[id] = PVP_HP
	mp.vivo[id] = true


# ---------- Final de la partida (decide el host) ----------
func pvp_revisar_fin():
	if not mp.get("pvp", false) or pvp_fin_enviado or not mp.en_carrera:
		return
	var terminar = false
	var equipos_presentes = {}
	for id in mp.nombres:
		equipos_presentes[mp.equipos.get(id, 0)] = true
		if int(mp.muertes.get(id, 0)) >= PVP_VIDAS:
			terminar = true
	if equipos_presentes.size() < 2:
		terminar = true
	if terminar:
		pvp_fin_enviado = true
		pvp_terminar()


func pvp_terminar():
	var datos = {}
	for id in mp.nombres:
		datos[id] = {"k": int(mp.kills.get(id, 0)), "m": int(mp.muertes.get(id, 0)), "hp": maxi(int(mp.hp.get(id, 0)), 0),
			"v": maxi(PVP_VIDAS - int(mp.muertes.get(id, 0)), 0), "p": int(mp.puntos.get(id, 0)), "o": mp.orden_muertes.find(id)}
	var ganadores = []
	var ids = mp.nombres.keys()
	ids.sort()
	if ids.size() == 2:
		# 1v1: gana el que tiene más vida (vidas que le quedan y luego HP)
		var a = ids[0]
		var b = ids[1]
		var pa = (PVP_VIDAS - datos[a]["m"]) * 1000 + datos[a]["hp"]
		var pb = (PVP_VIDAS - datos[b]["m"]) * 1000 + datos[b]["hp"]
		if pa > pb:
			ganadores = [a]
		elif pb > pa:
			ganadores = [b]
	else:
		# Más jugadores: gana el equipo/jugador con más kills (si empatan, con más vidas)
		var kills_eq = {}
		var vidas_eq = {}
		for id in ids:
			var e = int(mp.equipos.get(id, 0))
			kills_eq[e] = int(kills_eq.get(e, 0)) + datos[id]["k"]
			vidas_eq[e] = int(vidas_eq.get(e, 0)) + (PVP_VIDAS - datos[id]["m"])
		var mejor_e = -1
		var empate = false
		for e in kills_eq:
			if mejor_e == -1 or kills_eq[e] > kills_eq[mejor_e] or (kills_eq[e] == kills_eq[mejor_e] and vidas_eq[e] > vidas_eq[mejor_e]):
				mejor_e = e
				empate = false
			elif kills_eq[e] == kills_eq[mejor_e] and vidas_eq[e] == vidas_eq[mejor_e]:
				empate = true
		if not empate:
			for id in ids:
				if int(mp.equipos.get(id, 0)) == mejor_e:
					ganadores.append(id)
	pvp_fin.rpc({"ganadores": ganadores, "datos": datos, "nombres": mp.nombres, "equipos": mp.equipos})


@rpc("authority", "call_local", "reliable")
func pvp_fin(res: Dictionary):
	mp.en_carrera = false
	mp.nombres = res["nombres"]
	pvp_mostrar_resultados(res)


func pvp_mostrar_resultados(res: Dictionary):
	get_tree().paused = true
	if is_instance_valid(pausa_capa):
		pausa_capa.queue_free()
		pausa_capa = null
	mp_capa_resultados = CanvasLayer.new()
	mp_capa_resultados.layer = 110
	mp_capa_resultados.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(mp_capa_resultados)
	var fondo = ColorRect.new()
	fondo.color = Color(0, 0, 0, 1)
	mp_capa_resultados.add_child(fondo)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centro = CenterContainer.new()
	mp_capa_resultados.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var caja = VBoxContainer.new()
	caja.add_theme_constant_override("separation", 12)
	centro.add_child(caja)
	var titulo = Label.new()
	titulo.text = t("mp_results")
	titulo.add_theme_font_size_override("font_size", 60)
	titulo.modulate = Color(0, 0.6, 1)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(titulo)
	var gan = Label.new()
	if res["ganadores"].is_empty():
		gan.text = t("pvp_draw")
	else:
		var nombres_g = []
		for id in res["ganadores"]:
			nombres_g.append(str(res["nombres"].get(id, "?")))
		gan.text = t("pvp_win") % " + ".join(nombres_g)
	gan.add_theme_font_size_override("font_size", 40)
	gan.modulate = Color(1, 0.84, 0)
	gan.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(gan)
	# Leaderboard: ordenada por puntos
	var ids = res["datos"].keys()
	ids.sort_custom(func(x, y): return res["datos"][x]["p"] > res["datos"][y]["p"])
	var titulos = {"es": ["#", "Jugador", "Puntos", "Kills", "Vidas", "Cayó"],
		"en": ["#", "Player", "Points", "Kills", "Lives", "Died"],
		"ru": ["#", "Игрок", "Очки", "Убийства", "Жизни", "Погиб"]}
	var tabla = GridContainer.new()
	tabla.columns = 6
	tabla.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tabla.add_theme_constant_override("h_separation", 36)
	tabla.add_theme_constant_override("v_separation", 8)
	caja.add_child(tabla)
	var filas_t = [titulos.get(idioma, titulos["en"])]
	for i in range(ids.size()):
		var d = res["datos"][ids[i]]
		# "Cayó": orden de la primera muerte (1º = el primero en morir)
		var cayo = "-" if int(d["o"]) < 0 else "%dº" % (int(d["o"]) + 1)
		filas_t.append([str(i + 1), str(res["nombres"].get(ids[i], "?")), str(d["p"]), str(d["k"]), str(d["v"]), cayo])
	for n in range(filas_t.size()):
		for texto in filas_t[n]:
			var l = Label.new()
			l.text = texto
			l.add_theme_font_size_override("font_size", 26)
			l.modulate = Color(0.6, 0.6, 0.6) if n == 0 else COLORES_MP[int(res["equipos"].get(ids[n - 1], 0)) % 4]
			tabla.add_child(l)
	var volver = crear_boton_en(caja, t("mp_back_lobby"), 420, 70, 30)
	volver.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	volver.pressed.connect(mp_volver_a_sala)
	var salir = crear_boton_en(caja, t("mp_leave"), 300, 60, 26)
	salir.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	salir.pressed.connect(mp_salir)
	volver.grab_focus.call_deferred()


# Fantasmas del PVP: se ven siempre que estén vivos (el mapa es el mismo para todos)
func pvp_actualizar_fantasmas(delta):
	var yo = multiplayer.get_unique_id()
	for id in mp.nombres:
		if id == yo:
			continue
		var g = mp_fantasma(id)
		mp_poner_accesorio(g, id)
		var visible_ = mp.vivo.get(id, true) and mp.pos.has(id)
		g.visible = visible_
		g.modulate = Color(1, 0.5, 0.5, 0.6) if mp.caido.has(id) else Color(1, 1, 1, 1)
		if visible_:
			var objetivo: Vector2 = mp.pos[id]
			var posicion_anterior: Vector2 = g.position
			if g.position.distance_to(objetivo) > 200.0:
				g.position = objetivo
			else:
				g.position = g.position.lerp(objetivo, clampf(delta * 14.0, 0.0, 1.0))
			# Animación sutil exclusiva de bots: inclinación y compresión al desplazarse.
			# No altera colisiones, velocidad, posición de red ni el aspecto de jugadores reales.
			if int(id) < 0 and g.get_child_count() > 0 and g.get_child(0) is Sprite2D:
				var sprite_bot := g.get_child(0) as Sprite2D
				var desplazamiento: Vector2 = g.position - posicion_anterior
				var inclinacion = clampf(desplazamiento.y * 0.004, -0.10, 0.10)
				sprite_bot.rotation = lerpf(sprite_bot.rotation, inclinacion, clampf(delta * 9.0, 0.0, 1.0))
				var compresion = 1.0 + minf(desplazamiento.length() * 0.0007, 0.025)
				var escala_base = escala_personaje()
				sprite_bot.scale = Vector2(escala_base.x * compresion, escala_base.y / compresion)
	for id in mp_fantasmas.keys():
		if not mp.nombres.has(id):
			mp_fantasmas[id].queue_free()
			mp_fantasmas.erase(id)


# ==========================================
# BOTS (comando de consola "bot", solo el dueño)
# ==========================================
# Los bots viven en la lista de jugadores con id negativo (-1, -2...). Los controla el host:
# en RACE avanzan por los niveles a su ritmo; en PVP se mueven, disparan y reaparecen.
var bots_sim = {}
var bot_tick = 0
var bot_serial = 0
# Mapas de navegación completos por nivel/intento para que cada bot planifique rutas.
var bots_mapas_nav: Dictionary = {}
# Metadatos capturados junto con cada mapa; evita reutilizar puerta/spawn globales de otro nivel.
var bots_datos_nivel: Dictionary = {}
# Evita lanzar varias capturas simultáneas del mismo nivel.
var bots_mapas_cacheando: Dictionary = {}
# Perfil único: conserva exactamente el comportamiento original de MEDIUM.
var bots_dificultad: String = "medium"
var bots_mapas_fallidos: Dictionary = {}
var bots_pvp_grid: AStarGrid2D


# Solo el host: llena todos los huecos libres de la sala con bots. Devuelve el texto para la consola.
func mp_llenar_bots() -> String:
	if not mp.host or mp.en_carrera:
		return t("bot_no_ahora")
	var agregados = 0
	while mp.nombres.size() < mp.max:
		var id = -1
		while mp.nombres.has(id):
			id -= 1
		var k = 1
		while ("BOT%d" % k) in mp.nombres.values():
			k += 1
		mp.nombres[id] = "BOT%d" % k
		agregados += 1
	if agregados == 0:
		return t("bot_sala_llena")
	mp_difundir()
	return t("bot_agregado") % agregados


# Teletransporta la progresión simulada de un bot durante una carrera RACE.
# El host es la autoridad de bots_sim; los clientes reciben el nuevo estado por mp_bot_estado.
# Devuelve el punto de aparición real que usa el jugador en el nivel actual.
# Los bots de carrera reutilizan esta posición para no aparecer desplazados hacia arriba.
func bot_carrera_punto_spawn(_id: int = 0, nivel: int = -1, intento: int = -1) -> Vector2:
	# El spawn de un nivel ya visitado se toma de su captura, nunca de spawn_libre global.
	var n = nivel if nivel > 0 else nivel_actual
	var it = intento if intento >= 0 else mp_intento
	var datos: Dictionary = bots_datos_nivel.get(bot_carrera_clave_mapa(n, it), {})
	if datos.has("spawn"):
		return datos["spawn"]
	# Solo se permite el spawn global para el nivel que está realmente cargado.
	if n == nivel_actual and spawn_libre != Vector2.ZERO:
		return spawn_libre
	return Vector2(96.0, 5.0 * tamaño_bloque + 32.0)


func bot_carrera_puerta_nivel(nivel: int, intento: int) -> Vector2:
	var datos: Dictionary = bots_datos_nivel.get(bot_carrera_clave_mapa(nivel, intento), {})
	if datos.has("puerta"):
		return datos["puerta"]
	# No usar la puerta global si pertenece a otro nivel.
	if nivel == nivel_actual and is_instance_valid(puerta):
		return puerta.position
	return Vector2(1120.0, 160.0)


func bot_carrera_carril_y(id: int) -> float:
	# Ocho carriles verticales estables para que las rutas se abran desde el spawn común.
	var carriles = [84.0, 152.0, 220.0, 288.0, 356.0, 424.0, 492.0, 560.0]
	return float(carriles[posmod(absi(id) - 1, carriles.size())])


func mp_tp_bot(id: int, nivel: int):
	if not mp.get("host", false) or not mp.get("en_carrera", false) or mp.get("pvp", false):
		return false
	if not mp.nombres.has(id) or id >= 0 or nivel < 1 or nivel > int(mp.meta) or mp_pos_llegada(id) >= 0:
		return false
	if not bots_sim.has(id):
		# Por si el comando llega justo al iniciar la carrera, crea el estado RACE del bot.
		bots_sim[id] = {"mod": "base", "mira": 0.0, "nivel": 1, "t": 0.0, "dur": randf_range(16.0, 32.0), "patron": ["zigzag", "escalador", "cauto", "erratico"][randi() % 4], "fase": randf_range(0.0, TAU), "cambio": randf_range(0.5, 1.4), "objetivo_y": bot_carrera_punto_spawn(id).y, "sentido": [-1.0, 1.0][randi() % 2]}
	var b: Dictionary = bots_sim[id]
	var spawn_tp = bot_carrera_punto_spawn(id)
	b["nivel"] = nivel
	b["intento_nivel"] = mp_intento
	b["nivel_pos"] = -1
	b["t"] = 0.0
	b["pos"] = spawn_tp
	b["spawn_y"] = spawn_tp.y
	b["objetivo_y"] = bot_carrera_carril_y(id)
	b["atascado"] = 0.0
	b["esperando_mapa"] = false
	b["spawn_distribuido"] = false
	b["cambio"] = randf_range(0.8, 1.5)
	b["t_virtual"] = 0.0
	b["dur_virtual"] = 0.0
	bots_sim[id] = b
	mp.progreso[id] = nivel
	mp.intentos[id] = 0
	mp.pos[id] = spawn_tp
	mp_guardar_aspecto(id, "", str(b.get("mod", "base")), float(b.get("mira", 0.0)))
	mp_bot_estado.rpc(id, nivel, 0, mp.pos[id], str(b.get("mod", "base")), float(b.get("mira", 0.0)))
	mp_actualizar_hud()
	return true


func mp_bot_resultado(texto: String):
	if consola_aviso and is_instance_valid(consola_aviso):
		consola_aviso.modulate = Color(0.4, 1, 0.4)
		consola_aviso.text = texto


@rpc("any_peer", "call_remote", "reliable")
func mp_pedir_bot():
	if not mp.host:
		return
	var emisor = multiplayer.get_remote_sender_id()
	if str(mp.nombres.get(emisor, "")) != NOMBRE_DUENO:
		return
	mp_bot_respuesta.rpc_id(emisor, mp_llenar_bots())


@rpc("authority", "call_remote", "reliable")
func mp_bot_respuesta(texto: String):
	mp_bot_resultado(texto)


func mp_pos_de(id) -> Vector2:
	if id == multiplayer.get_unique_id():
		return jugador.position if jugador else Vector2.ZERO
	return mp.pos.get(id, Vector2(-999, -999))


func bots_iniciar():
	bots_sim = {}
	bots_mapas_nav.clear()
	bots_datos_nivel.clear()
	bots_mapas_cacheando.clear()
	bots_mapas_fallidos.clear()
	bots_pvp_grid = null
	bot_tick = 0
	if not mp.get("host", false):
		return
	for id in mp.nombres:
		if int(id) >= 0:
			continue
		if mp.get("pvp", false):
			bots_sim[id] = {"mod": ["base", "ilp", "ily", "ilg", "ilb", "ils"][randi() % 6], "mira": 0.0, "pos": pvp_punto(id), "cd": randf_range(0.8, 1.5), "rev": 0.0, "muerto": false,
				"inv": 0.0, "hp": PVP_HP, "lado": 1.0, "t_lado": randf_range(1.0, 2.0)}
			mp.pos[id] = pvp_punto(id)
		else:
			var spawn_bot = bot_carrera_punto_spawn(int(id))
			bots_sim[id] = {"mod": ["base", "ilp", "ily", "ilg", "ilb", "ils"][randi() % 6], "mira": 0.0, "nivel": 1, "intento_nivel": mp_intento, "t": 0.0, "dur": randf_range(16.0, 32.0), "pos": spawn_bot, "spawn_y": spawn_bot.y, "patron": ["zigzag", "escalador", "cauto", "erratico"][randi() % 4], "fase": randf_range(0.0, TAU), "cambio": randf_range(0.5, 1.4), "objetivo_y": bot_carrera_carril_y(int(id)), "sentido": [-1.0, 1.0][randi() % 2], "ruta": [], "ruta_t": 0.0, "atascado": 0.0, "spawn_distribuido": false, "esperando_mapa": true}
			mp.progreso[id] = 1
			mp.intentos[id] = 0
	# La captura se solicita DESPUÉS de limpiar e inicializar la simulación.
	# Así no se pierde por una carrera entre terminar_generacion() y bots_iniciar().
	if not mp.get("pvp", false):
		bot_carrera_cachear_mapa.call_deferred(nivel_actual, mp_intento)


func bots_procesar(delta):
	if bots_sim.is_empty() or (mp_congelado and not mp.get("espectando", false)) or not mp.get("en_carrera", false) or multiplayer.multiplayer_peer == null:
		return
	bot_tick += 1
	for id in bots_sim.keys():
		if not mp.nombres.has(id):
			bots_sim.erase(id)
			continue
		var b: Dictionary = bots_sim[id]
		if mp.get("pvp", false):
			bot_pvp(id, b, delta)
		else:
			bot_carrera(id, b, delta)
		mp_guardar_aspecto(id, "", str(b["mod"]), float(b["mira"]))
		if bot_tick % 3 == 0 and mp.pos.has(id):
			mp_bot_estado.rpc(id, int(mp.progreso.get(id, 1)), int(mp.intentos.get(id, 0)), mp.pos[id], str(b["mod"]), float(b["mira"]))


@rpc("authority", "call_remote", "unreliable_ordered")
func mp_bot_estado(id: int, nivel: int, intento: int, p: Vector2, mod: String = "base", mira: float = 0.0):
	mp_guardar_aspecto(id, "", mod, mira)
	mp.progreso[id] = nivel
	mp.intentos[id] = intento
	mp.pos[id] = p


# Construye una representación navegable de TODO el nivel cargado. Se guarda por
# nivel e intento: los bots que van por detrás reutilizan el mapa que ya recorrió el host.
func bot_carrera_clave_mapa(nivel: int, intento: int) -> String:
	return "%d:%d" % [nivel, intento]


func bot_carrera_cachear_mapa(nivel: int, intento: int) -> void:
	if not mp.get("en_carrera", false) or mp.get("pvp", false):
		return
	var clave = bot_carrera_clave_mapa(nivel, intento)
	# Si ya existe un mapa y sus metadatos, no se vuelve a consultar el mundo.
	if bots_mapas_nav.has(clave) and bots_datos_nivel.has(clave):
		return
	if bots_mapas_cacheando.has(clave):
		return
	# Jefe y tutorial de dash no se navegan; un mapa sin ruta no se reintenta en 5 s.
	if nivel == nivel_jefe or nivel == 39 or Time.get_ticks_msec() - int(bots_mapas_fallidos.get(clave, -10000)) < 5000:
		return
	bots_mapas_cacheando[clave] = true
	# Los bloques del juego miden 64 px. Una cuadrícula de 32 px da dos
	# celdas por bloque y evita el desfase de la cuadrícula anterior de 24 px.
	# Se reintenta la captura porque las colisiones se incorporan al mundo físico
	# después de que termina la generación del nivel.
	for reintento in range(8):
		await get_tree().physics_frame
		await get_tree().physics_frame
		# El host pudo cambiar de nivel mientras esperábamos.
		if nivel != nivel_actual or intento != mp_intento:
			bots_mapas_cacheando.erase(clave)
			return
		var grid = AStarGrid2D.new()
		grid.region = Rect2i(0, 0, 36, 20)
		grid.cell_size = Vector2(32.0, 32.0)
		grid.offset = Vector2(16.0, 16.0)
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		grid.update()
		var mundo = get_world_2d()
		if mundo == null:
			bots_mapas_cacheando.erase(clave)
			return
		# La navegación debe reservar el mismo espacio que el jugador:
		# hitbox rectangular de 50x50 px, no el círculo pequeño anterior.
		var forma = RectangleShape2D.new()
		forma.size = Vector2(50.0, 50.0)
		var consulta = PhysicsShapeQueryParameters2D.new()
		consulta.shape = forma
		consulta.collision_mask = 0xFFFFFFFF
		consulta.collide_with_bodies = true
		consulta.collide_with_areas = false
		consulta.exclude = []
		if is_instance_valid(jugador):
			consulta.exclude.append(jugador.get_rid())
		if is_instance_valid(puerta):
			consulta.exclude.append(puerta.get_rid())
		# Los bloques negros se abren con la linterna: no cuentan como pared.
		for negro in get_tree().get_nodes_in_group("negros"):
			consulta.exclude = consulta.exclude + [negro.get_rid()]
		var estado = mundo.direct_space_state
		for y in range(20):
			for x in range(36):
				var celda = Vector2i(x, y)
				var centro = grid.get_point_position(celda)
				if centro.x < 16.0 or centro.x > 1136.0 or centro.y < 16.0 or centro.y > 624.0:
					grid.set_point_solid(celda, true)
					continue
				consulta.transform = Transform2D(0.0, centro)
				if not estado.intersect_shape(consulta, 1).is_empty():
					grid.set_point_solid(celda, true)
		# Los bots esquivan los bloques rojos siempre que quede un camino.
		var rojas: Array = []
		for rojo in get_tree().get_nodes_in_group("rojos"):
			if rojo.is_queued_for_deletion() or rojo.is_in_group("boss"):
				continue
			var zona = Rect2(rojo.position, Vector2(64, 64)).grow(6.0)
			for y in range(20):
				for x in range(36):
					var c = Vector2i(x, y)
					if zona.has_point(grid.get_point_position(c)) and not grid.is_point_solid(c):
						grid.set_point_solid(c, true)
						rojas.append(c)
		var spawn_capturado = spawn_libre if spawn_libre != Vector2.ZERO else Vector2(96.0, 5.0 * tamaño_bloque + 32.0)
		var puerta_capturada = puerta.position if is_instance_valid(puerta) else Vector2(1120.0, 160.0)
		var inicio = bot_carrera_celda_libre_cercana(grid, spawn_capturado, 7)
		var meta = bot_carrera_celda_libre_cercana(grid, puerta_capturada + Vector2(-28.0, 0.0), 9)
		# No se guarda un mapa incompleto: los bots necesitan una conexión real
		# entre el spawn y la entrada de la puerta para poder salir del nivel.
		if inicio.x < 0 or meta.x < 0 or grid.get_id_path(inicio, meta, false).is_empty():
			for c in rojas:
				grid.set_point_solid(c, false)
			inicio = bot_carrera_celda_libre_cercana(grid, spawn_capturado, 7)
			meta = bot_carrera_celda_libre_cercana(grid, puerta_capturada + Vector2(-28.0, 0.0), 9)
		if inicio.x >= 0 and meta.x >= 0:
			var camino_prueba = grid.get_id_path(inicio, meta, false)
			if not camino_prueba.is_empty():
				bots_mapas_nav[clave] = grid
				print("[BOTS] Mapa listo: nivel %d, intento %d; ruta válida de %d celdas." % [nivel, intento, camino_prueba.size()])
				bots_datos_nivel[clave] = {
					"nivel": nivel,
					"intento": intento,
					"puerta": puerta_capturada,
					"spawn": spawn_capturado
				}
				while bots_mapas_nav.size() > 50:
					var vieja = bots_mapas_nav.keys()[0]
					bots_mapas_nav.erase(vieja)
					bots_datos_nivel.erase(vieja)
				bots_mapas_cacheando.erase(clave)
				return
	# Si el mapa aún no conecta spawn y puerta, se deja sin guardar para que
	# los bots esperen y el siguiente intento vuelva a capturar las colisiones.
	print("[BOTS] Mapa pendiente: nivel %d, intento %d; no se encontró ruta completa." % [nivel, intento])
	bots_mapas_fallidos[clave] = Time.get_ticks_msec()
	bots_mapas_cacheando.erase(clave)


func bot_carrera_celda_libre_cercana(grid: AStarGrid2D, posicion: Vector2, radio_max: int = 7) -> Vector2i:
	var base = bot_carrera_id_celda(grid, posicion)
	for radio in range(radio_max + 1):
		for oy in range(-radio, radio + 1):
			for ox in range(-radio, radio + 1):
				var prueba = base + Vector2i(ox, oy)
				if grid.is_in_boundsv(prueba) and not grid.is_point_solid(prueba):
					return prueba
	return Vector2i(-1, -1)


func bot_carrera_id_celda(grid: AStarGrid2D, p: Vector2) -> Vector2i:
	# El offset se fija en media celda (16 px), así cada punto queda centrado
	# dentro de su bloque virtual de 32 px.
	var local = (p - grid.offset) / grid.cell_size
	return Vector2i(roundi(local.x), roundi(local.y))


func bot_carrera_trayecto_grid_libre(grid: AStarGrid2D, origen: Vector2, destino: Vector2) -> bool:
	# La ruta se valida contra EL MAPA DEL BOT, no contra las colisiones del
	# nivel que tenga cargado el jugador en este momento.
	var distancia = origen.distance_to(destino)
	var pasos = maxi(1, int(ceil(distancia / 8.0)))
	for i in range(1, pasos + 1):
		var punto = origen.lerp(destino, float(i) / float(pasos))
		var celda = bot_carrera_id_celda(grid, punto)
		if not grid.is_in_boundsv(celda) or grid.is_point_solid(celda):
			return false
	return true


# Separación local: evita que los bots se monten unos sobre otros sin
# cambiar su ruta global. Solo considera bots del mismo nivel e intento.
func bot_carrera_vector_separacion(id: int, b: Dictionary, pos: Vector2) -> Vector2:
	var separacion := Vector2.ZERO
	var nivel_bot := int(b.get("nivel", 1))
	var intento_bot := int(b.get("intento_nivel", mp_intento))
	var radio := 54.0
	for otro_id in bots_sim.keys():
		if int(otro_id) == id:
			continue
		var otro: Dictionary = bots_sim[otro_id]
		if int(otro.get("nivel", 1)) != nivel_bot or int(otro.get("intento_nivel", mp_intento)) != intento_bot:
			continue
		var otra_pos: Vector2 = otro.get("pos", pos)
		var diferencia := pos - otra_pos
		var distancia := diferencia.length()
		if distancia < radio:
			# Si aparecen exactamente juntos, usa una dirección estable por ID.
			var direccion := diferencia.normalized()
			if direccion == Vector2.ZERO:
				direccion = Vector2.RIGHT.rotated(float(posmod(absi(id * 37 + int(otro_id) * 13), 360)) * PI / 180.0)
			separacion += direccion * (1.0 - distancia / radio)
	return separacion


func bot_carrera_candidato_separado(id: int, b: Dictionary, grid: AStarGrid2D, origen: Vector2, objetivo: Vector2, velocidad: float, delta: float) -> Vector2:
	var direccion := (objetivo - origen).normalized()
	if direccion == Vector2.ZERO:
		return origen
	var empuje := bot_carrera_vector_separacion(id, b, origen)
	var direccion_ajustada := (direccion + empuje * 1.15).normalized()
	if direccion_ajustada == Vector2.ZERO:
		direccion_ajustada = direccion
	var direcciones: Array[Vector2] = [direccion_ajustada, direccion_ajustada.rotated(0.38), direccion_ajustada.rotated(-0.38), direccion_ajustada.rotated(0.78), direccion_ajustada.rotated(-0.78), direccion]
	for dir in direcciones:
		var candidato := origen + dir * velocidad * delta
		# Los bots no se bloquean físicamente entre sí. La separación solo modifica
		# la dirección preferida; impedir el paso por proximidad los dejaba inmóviles
		# cuando varios compartían el mismo carril.
		if bot_carrera_trayecto_grid_libre(grid, origen, candidato):
			return candidato
	return origen


# Movimiento de respaldo: los bots no quedan congelados si A* no consigue
# construir una ruta. Usa consultas físicas con la misma hitbox y nunca atraviesa
# cuerpos sólidos. Prueba desvíos laterales para rodear obstáculos.
func bot_carrera_trayecto_fisico_libre(origen: Vector2, destino: Vector2) -> bool:
	var distancia := origen.distance_to(destino)
	var pasos := maxi(1, int(ceil(distancia / 6.0)))
	for i in range(1, pasos + 1):
		if not bot_carrera_posicion_libre(origen.lerp(destino, float(i) / float(pasos))):
			return false
	return true


func bot_carrera_mover_respaldo(id: int, b: Dictionary, origen: Vector2, destino: Vector2, velocidad: float, delta: float) -> Vector2:
	if int(b.get("nivel", 1)) != nivel_actual or int(b.get("intento_nivel", mp_intento)) != mp_intento:
		return origen
	var hacia_meta := (destino - origen).normalized()
	if hacia_meta == Vector2.ZERO:
		return origen
	var empuje := bot_carrera_vector_separacion(id, b, origen)
	var base := (hacia_meta + empuje * 0.8).normalized()
	if base == Vector2.ZERO:
		base = hacia_meta
	var angulos := [0.0, 0.42, -0.42, 0.82, -0.82, 1.2, -1.2, 1.57, -1.57]
	var mejor := origen
	var mejor_puntuacion := -INF
	var paso := minf(velocidad * delta, 8.0)
	for angulo in angulos:
		var direccion := base.rotated(float(angulo)).normalized()
		var candidato := origen + direccion * paso
		if not bot_carrera_trayecto_fisico_libre(origen, candidato):
			continue
		var avance_meta := direccion.dot(hacia_meta)
		var distancia_final := candidato.distance_to(destino)
		var puntuacion := avance_meta * 100.0 - distancia_final * 0.002
		# Desempate estable para que cada bot no elija siempre el mismo desvío.
		puntuacion += float(posmod(absi(id * 17 + int(angulo * 100.0)), 7)) * 0.001
		if puntuacion > mejor_puntuacion:
			mejor_puntuacion = puntuacion
			mejor = candidato
	return mejor


func bot_carrera_posicion_libre(p: Vector2) -> bool:
	if p.x < 24.0 or p.x > 1128.0 or p.y < 42.0 or p.y > 598.0:
		return false
	var mundo = get_world_2d()
	if mundo == null:
		return true
	# Comprobación física equivalente a la hitbox real del jugador.
	var forma = RectangleShape2D.new()
	forma.size = Vector2(50.0, 50.0)
	var consulta = PhysicsShapeQueryParameters2D.new()
	consulta.shape = forma
	consulta.transform = Transform2D(0.0, p)
	consulta.collision_mask = 0xFFFFFFFF
	consulta.collide_with_bodies = true
	consulta.collide_with_areas = false
	consulta.exclude = []
	if is_instance_valid(jugador):
		consulta.exclude.append(jugador.get_rid())
	if is_instance_valid(puerta):
		consulta.exclude.append(puerta.get_rid())
	return mundo.direct_space_state.intersect_shape(consulta, 1).is_empty()


# Cada bot conserva un estilo, pero decide con anticipación un carril de llegada.
# El cambio de altura es deliberado y lento; no se sortea una dirección cada frame.
func bot_carrera_actualizar_patron(id: int, b: Dictionary, delta: float, spawn_y: float) -> float:
	b["fase"] = float(b.get("fase", 0.0)) + delta
	b["cambio"] = float(b.get("cambio", 2.0)) - delta
	var patron = str(b.get("patron", "cauto"))
	var objetivo = float(b.get("objetivo_y", spawn_y))
	var dificultad = bots_dificultad.to_lower()
	if float(b["cambio"]) <= 0.0:
		var sentido = float(b.get("sentido", 1.0))
		if dificultad == "hard":
			# Difícil: cada bot conserva un carril propio. No cambia de altura
			# constantemente, evitando que oscile entre paredes o se amontone.
			var carriles_hard = [96.0, 164.0, 232.0, 300.0, 368.0, 436.0, 504.0, 552.0]
			var indice_hard = posmod(absi(id) - 1, carriles_hard.size())
			objetivo = carriles_hard[indice_hard]
		elif dificultad == "easy":
			# Fácil: mantiene carriles amplios y cambia de plan pocas veces.
			objetivo = spawn_y + ([-65.0, 0.0, 65.0][randi() % 3])
		else:
			match patron:
				"zigzag":
					sentido *= -1.0
					objetivo = spawn_y + sentido * 125.0
				"escalador":
					objetivo = 90.0 if sentido < 0.0 else 540.0
					sentido *= -1.0
				"cauto":
					objetivo = spawn_y + ([-90.0, 0.0, 90.0][randi() % 3])
				"erratico":
					objetivo = [100.0, 220.0, 360.0, 500.0][randi() % 4]
		b["sentido"] = sentido
		b["objetivo_y"] = clampf(objetivo, 65.0, 570.0)
		if dificultad == "easy":
			b["cambio"] = randf_range(3.5, 5.0)
		elif dificultad == "hard":
			# Mantiene su carril durante bastante tiempo; solo reevalúa si se atasca.
			b["cambio"] = randf_range(5.0, 7.0)
		else:
			b["cambio"] = randf_range(3.0, 5.0)
	return float(b["objetivo_y"])


# Navegación A*: el bot conoce las zonas libres del nivel entero y sigue una ruta
# de celdas. Mantiene la misma velocidad configurada para el jugador.
func bot_carrera_registrar_puerta(id: int, b: Dictionary, nivel_bot: int, pos: Vector2) -> bool:
	# La puerta es un Area2D, no un cuerpo físico del bot. Por eso la llegada
	# se confirma por proximidad a su zona real, sin exigir entrar en un píxel exacto.
	var intento_bot = int(b.get("intento_nivel", mp_intento))
	var puerta_pos: Vector2 = bot_carrera_puerta_nivel(nivel_bot, intento_bot)
	var dentro_x = pos.x >= puerta_pos.x - 62.0 and pos.x <= puerta_pos.x + 54.0
	var dentro_y = absf(pos.y - puerta_pos.y) <= 58.0
	if not (dentro_x and dentro_y):
		return false
	bot_carrera_avanzar_nivel(id, b, nivel_bot)
	return true


func bot_carrera_avanzar_nivel(id: int, b: Dictionary, nivel_bot: int) -> void:
	if nivel_bot >= int(mp.meta):
		bots_sim.erase(id)
		mp_registrar_llegada(id, Time.get_ticks_msec() - int(mp.t0))
		return
	var siguiente := nivel_bot + 1
	b["nivel"] = siguiente
	b["nivel_pos"] = -1
	b["ruta"] = []
	b["ruta_t"] = 0.0
	b["atascado"] = 0.0
	b["t_virtual"] = 0.0
	b["dur_virtual"] = 0.0
	b["pos"] = bot_carrera_punto_spawn(id, siguiente, int(b.get("intento_nivel", mp_intento)))
	b["spawn_y"] = b["pos"].y
	b["spawn_distribuido"] = false
	bots_sim[id] = b
	mp.progreso[id] = siguiente
	mp.pos[id] = b["pos"]
	mp.intentos[id] = 0
	mp_actualizar_hud()


# Nivel que el host no tiene cargado: el bot lo "juega" por tiempo, según su dificultad.
# y = -999 oculta su fantasma (no hay mapa donde dibujarlo sin atravesar paredes).
func bot_carrera_virtual(id: int, b: Dictionary, nivel: int, delta: float) -> void:
	if float(b.get("dur_virtual", 0.0)) <= 0.0:
		var dur := 11.5
		if bots_dificultad == "easy":
			dur = 17.0
		elif bots_dificultad == "hard":
			dur = 8.0
		if nivel == nivel_jefe:
			dur *= 2.5
		elif (nivel >= nivel_slime and nivel < nivel_armas) or nivel >= nivel_slime2:
			dur *= 1.8
		elif nivel >= nivel_oscuridad:
			dur *= 1.35
		b["dur_virtual"] = dur * randf_range(0.85, 1.2)
	b["t_virtual"] = float(b.get("t_virtual", 0.0)) + delta
	var f := clampf(float(b["t_virtual"]) / float(b["dur_virtual"]), 0.0, 1.0)
	mp.pos[id] = Vector2(96.0 + f * 1000.0, -999.0)
	bots_sim[id] = b
	if f >= 1.0:
		bot_carrera_avanzar_nivel(id, b, nivel)


# Distribuye TODOS los bots del mismo nivel en una sola operación.
# La versión individual evaluaba a los bots que aún seguían en el spawn común,
# por lo que varios podían rechazarse mutuamente y terminar superpuestos.
func bot_carrera_distribuir_spawns_nivel(grid: AStarGrid2D, nivel: int, intento: int) -> void:
	var ids: Array = []
	for otro_id in bots_sim.keys():
		var otro: Dictionary = bots_sim[otro_id]
		if int(otro.get("nivel", 1)) == nivel and int(otro.get("intento_nivel", mp_intento)) == intento and not bool(otro.get("spawn_distribuido", false)):
			ids.append(otro_id)
	ids.sort()
	if ids.is_empty():
		return
	var spawn_base: Vector2 = bot_carrera_punto_spawn(int(ids[0]), nivel, intento)
	var centro := bot_carrera_celda_libre_cercana(grid, spawn_base, 8)
	var puerta_pos: Vector2 = bot_carrera_puerta_nivel(nivel, intento)
	var meta := bot_carrera_celda_libre_cercana(grid, puerta_pos + Vector2(-28.0, 0.0), 10)
	if centro.x < 0 or meta.x < 0:
		print("[BOTS] No se pudo distribuir spawn: nivel %d, intento %d; centro o puerta bloqueados." % [nivel, intento])
		return
	var candidatos: Array[Vector2i] = []
	# Solo se consideran celdas transitables y conectadas tanto al spawn como a la puerta.
	for radio in range(0, 9):
		for oy in range(-radio, radio + 1):
			for ox in range(-radio, radio + 1):
				if radio > 0 and maxi(absi(ox), absi(oy)) != radio:
					continue
				var celda := centro + Vector2i(ox, oy)
				if not grid.is_in_boundsv(celda) or grid.is_point_solid(celda):
					continue
				if grid.get_id_path(centro, celda, false).is_empty():
					continue
				if grid.get_id_path(celda, meta, false).is_empty():
					continue
				candidatos.append(celda)
	if candidatos.is_empty():
		print("[BOTS] Sin celdas alternativas conectadas: nivel %d, intento %d." % [nivel, intento])
		return
	var elegidas: Array[Vector2] = []
	# Respeta posiciones ya asignadas si la función vuelve a ejecutarse.
	for otro_id in bots_sim.keys():
		if ids.has(otro_id):
			continue
		var otro: Dictionary = bots_sim[otro_id]
		if int(otro.get("nivel", 1)) == nivel and int(otro.get("intento_nivel", mp_intento)) == intento and bool(otro.get("spawn_distribuido", false)):
			elegidas.append(otro.get("pos", spawn_base))
	for id in ids:
		var mejor_celda := Vector2i(-1, -1)
		var mejor_puntuacion := -INF
		for celda in candidatos:
			if elegidas.has(grid.get_point_position(celda)):
				continue
			var punto: Vector2 = grid.get_point_position(celda)
			var distancia_minima := 100000.0
			for usada in elegidas:
				distancia_minima = minf(distancia_minima, punto.distance_to(usada))
			if elegidas.is_empty():
				distancia_minima = 100.0
			# Prioriza separación entre bots sin alejarlos demasiado del spawn.
			var puntuacion := distancia_minima - punto.distance_to(spawn_base) * 0.28
			if puntuacion > mejor_puntuacion:
				mejor_puntuacion = puntuacion
				mejor_celda = celda
		if mejor_celda.x < 0:
			mejor_celda = centro
		var nueva_pos: Vector2 = grid.get_point_position(mejor_celda)
		# Si quedan suficientes celdas, evita que dos bots reciban la misma.
		if elegidas.has(nueva_pos):
			for alternativa in candidatos:
				var punto_alt: Vector2 = grid.get_point_position(alternativa)
				if not elegidas.has(punto_alt):
					nueva_pos = punto_alt
					break
		elegidas.append(nueva_pos)
		var b: Dictionary = bots_sim[id]
		b["pos"] = nueva_pos
		b["spawn_y"] = nueva_pos.y
		b["objetivo_y"] = nueva_pos.y
		b["ruta"] = []
		b["ruta_t"] = 0.0
		b["atascado"] = 0.0
		b["spawn_distribuido"] = true
		b["esperando_mapa"] = false
		b["nivel_pos"] = nivel
		bots_sim[id] = b
		mp.pos[id] = nueva_pos
		print("[BOTS] Spawn asignado a %s: nivel %d, posición %s." % [str(mp.nombres.get(id, id)), nivel, str(nueva_pos)])


func bot_carrera_distribuir_spawn(id: int, b: Dictionary, grid: AStarGrid2D, pos: Vector2) -> Vector2:
	# Cada bot recibe una celda propia, alcanzable desde la zona de spawn y
	# separada de las posiciones ya asignadas. No depende de la dificultad.
	if bool(b.get("spawn_distribuido", false)):
		return pos
	var centro := bot_carrera_celda_libre_cercana(grid, pos, 8)
	if centro.x < 0:
		b["spawn_distribuido"] = true
		return pos
	var puerta_pos: Vector2 = bot_carrera_puerta_nivel(int(b.get("nivel", 1)), int(b.get("intento_nivel", mp_intento)))
	var meta := bot_carrera_celda_libre_cercana(grid, puerta_pos + Vector2(-28.0, 0.0), 10)
	var candidatos: Array[Vector2i] = []
	# Búsqueda por anillos: prioriza estar cerca del spawn, pero amplía el radio
	# si ya hay muchos bots o el pasillo inicial es estrecho.
	for radio in range(2, 13):
		for oy in range(-radio, radio + 1):
			for ox in range(-radio, radio + 1):
				if maxi(absi(ox), absi(oy)) != radio:
					continue
				var celda := centro + Vector2i(ox, oy)
				if not grid.is_in_boundsv(celda) or grid.is_point_solid(celda):
					continue
				candidatos.append(celda)
	# Orden estable distinto por ID para que no todos prueben primero la misma zona.
	candidatos.sort_custom(func(a: Vector2i, c: Vector2i) -> bool:
		var da := Vector2(float(a.x - centro.x), float(a.y - centro.y)).length_squared()
		var dc := Vector2(float(c.x - centro.x), float(c.y - centro.y)).length_squared()
		if da == dc:
			return posmod(a.x * 17 + a.y * 31 + absi(id) * 13, 97) < posmod(c.x * 17 + c.y * 31 + absi(id) * 13, 97)
		return da < dc
	)
	for celda in candidatos:
		var candidato: Vector2 = grid.get_point_position(celda)
		var ocupado := false
		for otro_id in bots_sim.keys():
			if int(otro_id) == id:
				continue
			var otro: Dictionary = bots_sim[otro_id]
			if int(otro.get("nivel", 1)) != int(b.get("nivel", 1)) or int(otro.get("intento_nivel", mp_intento)) != int(b.get("intento_nivel", mp_intento)):
				continue
			var otra_pos: Vector2 = otro.get("pos", candidato)
			if candidato.distance_to(otra_pos) < 60.0:
				ocupado = true
				break
		if ocupado:
			continue
		# No colocar a un bot en una isla de celdas libres sin salida hacia la puerta.
		if meta.x >= 0 and not grid.get_id_path(celda, meta, false).is_empty():
			b["spawn_distribuido"] = true
			return candidato
	# Último recurso: una celda libre cercana. Sigue evitando superponer bots.
	for celda in candidatos:
		var candidato: Vector2 = grid.get_point_position(celda)
		var libre := true
		for otro_id in bots_sim.keys():
			if int(otro_id) == id:
				continue
			var otro: Dictionary = bots_sim[otro_id]
			if int(otro.get("nivel", 1)) == int(b.get("nivel", 1)) and candidato.distance_to(otro.get("pos", candidato)) < 42.0:
				libre = false
				break
		if libre:
			b["spawn_distribuido"] = true
			return candidato
	b["spawn_distribuido"] = true
	return pos


func bot_carrera(id, b: Dictionary, delta):
	var nivel_bot = int(b.get("nivel", 1))
	var intento_bot = int(b.get("intento_nivel", mp_intento))
	mp.progreso[id] = nivel_bot
	var pos: Vector2 = b.get("pos", bot_carrera_punto_spawn(int(id)))
	if int(b.get("nivel_pos", -1)) != nivel_bot:
		pos = bot_carrera_punto_spawn(int(id), nivel_bot, intento_bot)
		b["nivel_pos"] = nivel_bot
		b["spawn_y"] = pos.y
		b["objetivo_y"] = bot_carrera_carril_y(int(id))
		b["ruta"] = []
		b["ruta_t"] = 0.0
		b["atascado"] = 0.0
	var puerta_pos: Vector2 = bot_carrera_puerta_nivel(nivel_bot, intento_bot)
	# Si el bot ya alcanzó la zona de puerta, se registra antes de recalcular ruta.
	if bot_carrera_registrar_puerta(int(id), b, nivel_bot, pos):
		return
	var clave = bot_carrera_clave_mapa(nivel_bot, intento_bot)
	var grid: AStarGrid2D = bots_mapas_nav.get(clave)
	if grid == null:
		if nivel_bot == nivel_actual and intento_bot == mp_intento and not bots_mapas_cacheando.has(clave):
			bot_carrera_cachear_mapa.call_deferred(nivel_bot, intento_bot)
		bot_carrera_virtual(int(id), b, nivel_bot, delta)
		return
	# Si ya iba avanzado "virtualmente", aparece en ese punto del camino real.
	if float(b.get("t_virtual", 0.0)) > 0.5:
		var f := clampf(float(b["t_virtual"]) / maxf(float(b.get("dur_virtual", 1.0)), 1.0), 0.0, 0.9)
		var desde := bot_carrera_celda_libre_cercana(grid, bot_carrera_punto_spawn(int(id), nivel_bot, intento_bot), 8)
		var hasta := bot_carrera_celda_libre_cercana(grid, puerta_pos + Vector2(-28.0, 0.0), 10)
		if desde.x >= 0 and hasta.x >= 0:
			var camino = grid.get_id_path(desde, hasta, false)
			if not camino.is_empty():
				pos = grid.get_point_position(camino[int(f * (camino.size() - 1))])
				b["pos"] = pos
				b["spawn_distribuido"] = true
		b["t_virtual"] = 0.0
	if not bool(b.get("spawn_distribuido", false)):
		bot_carrera_distribuir_spawns_nivel(grid, nivel_bot, intento_bot)
		b = bots_sim.get(id, b)
		pos = b.get("pos", pos)
		if not bool(b.get("spawn_distribuido", false)):
			# No deja al bot inmóvil si el mapa tiene una única celda accesible.
			b["spawn_distribuido"] = true
			b["esperando_mapa"] = false
			bots_sim[id] = b
	var spawn_y = float(b.get("spawn_y", pos.y))
	bot_carrera_actualizar_patron(int(id), b, delta, spawn_y)
	b["ruta_t"] = float(b.get("ruta_t", 0.0)) - delta
	var ruta: Array = b.get("ruta", [])
	# Una ruta válida se conserva; solo se recalcula al terminarla o tras atasco real.
	var necesita_ruta = (ruta.is_empty() and float(b.get("ruta_t", 0.0)) <= 0.0) or float(b.get("atascado", 0.0)) >= 1.35
	if necesita_ruta:
		var inicio = bot_carrera_id_celda(grid, pos)
		var punto_entrada = puerta_pos + Vector2(-28.0, 0.0)
		var indice_carril = posmod(absi(int(id)) - 1, 8)
		# El waypoint se calcula desde la posición ACTUAL, no desde coordenadas
		# fijas. Así un bot que aparece más adelante nunca recibe una meta detrás.
		# Cerca de la puerta se elimina el waypoint y se traza directo a la entrada.
		var distancia_puerta_x = puerta_pos.x - pos.x
		var carril_x = puerta_pos.x - 120.0
		var usar_carril_intermedio = bots_dificultad == "easy" and distancia_puerta_x > 240.0
		if usar_carril_intermedio:
			carril_x = minf(puerta_pos.x - 160.0, pos.x + maxf(120.0, distancia_puerta_x * 0.48))
		var altura_carril = clampf(float(b.get("objetivo_y", spawn_y)), 72.0, 564.0)
		# Pequeña variación estable por bot: rutas distintas sin hacer zigzag hacia atrás.
		altura_carril = clampf(altura_carril + float((indice_carril % 3) - 1) * 14.0, 72.0, 564.0)
		var carril = bot_carrera_id_celda(grid, Vector2(carril_x, altura_carril))
		var meta = bot_carrera_id_celda(grid, punto_entrada)
		# Ajusta inicio, waypoint y puerta a celdas transitables cercanas.
		var inicio_ok = false
		for radio in range(0, 7):
			for oy in range(-radio, radio + 1):
				for ox in range(-radio, radio + 1):
					var prueba = inicio + Vector2i(ox, oy)
					if grid.is_in_boundsv(prueba) and not grid.is_point_solid(prueba):
						inicio = prueba
						pos = grid.get_point_position(prueba)
						inicio_ok = true
						break
				if inicio_ok: break
			if inicio_ok: break
		var carril_ok = false
		for radio in range(0, 7):
			for oy in range(-radio, radio + 1):
				for ox in range(-radio, radio + 1):
					var prueba = carril + Vector2i(ox, oy)
					if grid.is_in_boundsv(prueba) and not grid.is_point_solid(prueba):
						carril = prueba
						carril_ok = true
						break
				if carril_ok: break
			if carril_ok: break
		var meta_ok = false
		for radio in range(0, 9):
			for oy in range(-radio, radio + 1):
				for ox in range(-radio, radio + 1):
					var prueba = meta + Vector2i(ox, oy)
					if grid.is_in_boundsv(prueba) and not grid.is_point_solid(prueba):
						meta = prueba
						meta_ok = true
						break
				if meta_ok: break
			if meta_ok: break
		ruta = []
		if inicio_ok and meta_ok:
			# Primero intenta mantener la ruta individual por carril. Si el waypoint
			# no conecta con la puerta, usa una ruta completa directa, nunca parcial.
			var ids: Array[Vector2i] = []
			if usar_carril_intermedio and carril_ok and carril != inicio and pos.x < puerta_pos.x - 240.0:
				var tramo_a = grid.get_id_path(inicio, carril, false)
				var tramo_b = grid.get_id_path(carril, meta, false)
				if not tramo_a.is_empty() and not tramo_b.is_empty():
					ids.append_array(tramo_a)
					if not tramo_b.is_empty():
						if ids.size() > 0 and tramo_b[0] == ids[ids.size() - 1]:
							tramo_b.pop_front()
						ids.append_array(tramo_b)
			if ids.is_empty():
				ids = grid.get_id_path(inicio, meta, false)
			for celda in ids:
				ruta.append(grid.get_point_position(celda))
		b["ruta"] = ruta
		b["ruta_t"] = 2.5
		b["atascado"] = 0.0
	if ruta.is_empty():
		# Si A* no encuentra camino, usa el respaldo físico en vez de dejar al bot
		# quieto indefinidamente. El respaldo no atraviesa cuerpos sólidos.
		var destino_respaldo := puerta_pos + Vector2(-34.0, 0.0)
		var velocidad_respaldo := maxf(1.0, float(velocidad_jugador) * 0.72)
		var avance_respaldo := bot_carrera_mover_respaldo(int(id), b, pos, destino_respaldo, velocidad_respaldo, delta)
		if avance_respaldo.distance_to(pos) > 0.05:
			pos = avance_respaldo
			b["atascado"] = 0.0
		else:
			b["atascado"] = float(b.get("atascado", 0.0)) + delta
		b["ruta"] = []
		b["ruta_t"] = 0.18
	else:
		var objetivo: Vector2 = ruta[0]
		while not ruta.is_empty() and pos.distance_to(objetivo) < 17.0:
			ruta.pop_front()
			if not ruta.is_empty(): objetivo = ruta[0]
		if not ruta.is_empty():
			# Velocidad propia del nivel del bot (no la del nivel que ve el host).
			var velocidad: float = velocidad_normal
			if (nivel_bot >= nivel_lento_desde and nivel_bot <= nivel_lento_hasta) or (nivel_bot >= nivel_lento2_desde and nivel_bot <= nivel_lento2_hasta):
				velocidad = velocidad_lenta
			if bots_dificultad == "easy":
				velocidad *= 0.75
			elif bots_dificultad == "medium":
				velocidad *= 0.9
			# El movimiento combina seguimiento de ruta y separación entre bots.
			# Si otro bot bloquea el paso, prueba desvíos pequeños sin atravesar paredes.
			var avance := bot_carrera_candidato_separado(int(id), b, grid, pos, objetivo, velocidad, delta)
			if avance.distance_to(pos) > 0.05:
				pos = avance
				b["atascado"] = 0.0
			else:
				# Si el avance A* no es físicamente posible, intenta un desvío seguro.
				b["atascado"] = float(b.get("atascado", 0.0)) + delta
				var avance_respaldo := bot_carrera_mover_respaldo(int(id), b, pos, puerta_pos + Vector2(-34.0, 0.0), velocidad, delta)
				if avance_respaldo.distance_to(pos) > 0.05:
					pos = avance_respaldo
					b["atascado"] = 0.0
				if float(b["atascado"]) >= 1.35:
					ruta = []
					b["ruta"] = []
					b["ruta_t"] = 0.0
		else:
			b["ruta"] = []
			b["ruta_t"] = 0.0
	b["ruta"] = ruta
	b["pos"] = pos
	bots_sim[id] = b
	mp.pos[id] = pos
	if bot_carrera_registrar_puerta(int(id), b, nivel_bot, pos):
		return


func bot_carrera_trayecto_libre(origen: Vector2, destino: Vector2) -> bool:
	var distancia = origen.distance_to(destino)
	var pasos = maxi(1, int(ceil(distancia / 6.0)))
	for i in range(1, pasos + 1):
		if not bot_carrera_posicion_libre(origen.lerp(destino, float(i) / float(pasos))):
			return false
	return true


# ---------- IA PVP ----------
func bot_pvp_crear_grid() -> void:
	bots_pvp_grid = AStarGrid2D.new()
	bots_pvp_grid.region = Rect2i(0, 0, 36, 20)
	bots_pvp_grid.cell_size = Vector2(32, 32)
	bots_pvp_grid.offset = Vector2(16, 16)
	bots_pvp_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	bots_pvp_grid.update()
	for y in range(20):
		for x in range(36):
			var c = Vector2i(x, y)
			if not bot_pvp_libre(bots_pvp_grid.get_point_position(c)):
				bots_pvp_grid.set_point_solid(c, true)


func bot_pvp_libre(p: Vector2) -> bool:
	if p.x < 30.0 or p.y < 30.0 or p.x > columnas * tamaño_bloque - 30.0 or p.y > filas * tamaño_bloque - 30.0:
		return false
	for r in pvp_obstaculos:
		if r.grow(26.0).has_point(p):
			return false
	return true


func bot_pvp_vision(a: Vector2, c: Vector2) -> bool:
	var pasos = maxi(1, int(a.distance_to(c) / 10.0))
	for i in range(pasos + 1):
		var p = a.lerp(c, float(i) / pasos)
		for r in pvp_obstaculos:
			if r.grow(7.0).has_point(p):
				return false
	return true


# Siguiente punto del camino que rodea los obstáculos
func bot_pvp_siguiente(pos: Vector2, destino: Vector2) -> Vector2:
	var a = bot_carrera_celda_libre_cercana(bots_pvp_grid, pos, 4)
	var c = bot_carrera_celda_libre_cercana(bots_pvp_grid, destino, 6)
	if a.x < 0 or c.x < 0:
		return destino
	var camino = bots_pvp_grid.get_id_path(a, c, true)
	if camino.size() < 2:
		return destino
	var punto = bots_pvp_grid.get_point_position(camino[1])
	if camino.size() > 2 and pos.distance_to(punto) < 20.0:
		punto = bots_pvp_grid.get_point_position(camino[2])
	return punto


# Punto detrás del obstáculo más cercano, respecto al rival
func bot_pvp_cobertura(pos: Vector2, rival: Vector2) -> Vector2:
	var mejor = pos
	var mejor_d = INF
	for r in pvp_obstaculos:
		var centro: Vector2 = r.get_center()
		var p = centro + (centro - rival).normalized() * (maxf(r.size.x, r.size.y) * 0.5 + 40.0)
		if bot_pvp_libre(p) and pos.distance_to(p) < mejor_d:
			mejor = p
			mejor_d = pos.distance_to(p)
	return mejor


# Dirección para apartarse de una bala que viene hacia el bot
func bot_pvp_esquivar(id, pos: Vector2) -> Vector2:
	for bala in pvp_balas:
		if bala["tirador"] == id or pvp_es_equipo(bala["tirador"], id):
			continue
		var v: Vector2 = bala["vel"]
		var rel: Vector2 = pos - bala["pos"]
		var tiempo = rel.dot(v) / v.length_squared()
		if tiempo > 0.0 and tiempo < 0.45:
			var cerca: Vector2 = bala["pos"] + v * tiempo
			if cerca.distance_to(pos) < 44.0:
				var lado = v.normalized().orthogonal()
				if lado.dot(pos - cerca) < 0.0:
					lado = -lado
				if not bot_pvp_libre(pos + lado * 40.0):
					lado = -lado
				return lado
	return Vector2.ZERO


func bot_pvp_mover(pos: Vector2, dir: Vector2, paso: float) -> Vector2:
	if dir == Vector2.ZERO:
		return pos
	for ang in [0.0, 0.6, -0.6, 1.3, -1.3]:
		var cand = pos + dir.normalized().rotated(ang) * paso
		if bot_pvp_libre(cand):
			return cand
	return pos


# Devuelve "rapido", "tranquilo", "pelear" o "huir" según la vida, el tiempo y los enemigos
func bot_pvp_plan_rescate(id, b: Dictionary, pos: Vector2, aliado) -> String:
	var pa = mp_pos_de(aliado)
	# Distancia real rodeando obstáculos
	var recorrido = pos.distance_to(pa)
	var a = bot_carrera_celda_libre_cercana(bots_pvp_grid, pos, 4)
	var c = bot_carrera_celda_libre_cercana(bots_pvp_grid, pa, 6)
	if a.x >= 0 and c.x >= 0:
		var camino = bots_pvp_grid.get_id_path(a, c, true)
		recorrido = maxf(recorrido, (camino.size() - 1) * 34.0)
	var necesito = maxf(recorrido - PVP_REANIMAR_DIST, 0.0) / velocidad_normal + PVP_REANIMAR_T
	var margen = float(mp.caido[aliado]["t"]) - necesito
	# Enemigos en pie que ven al caído o al bot
	var peligro = 0
	for otro in mp.nombres:
		if pvp_es_equipo(otro, id) or not mp.vivo.get(otro, true) or mp.caido.has(otro):
			continue
		var pe = mp_pos_de(otro)
		if pe.x < -900:
			continue
		if (pe.distance_to(pa) < 330.0 and bot_pvp_vision(pe, pa)) or (pe.distance_to(pos) < 250.0 and bot_pvp_vision(pe, pos)):
			peligro += 1
	var poca_vida = int(b["hp"]) <= 30
	if poca_vida and peligro > 0:
		return "huir"
	if margen < 0.0:
		return "huir" if poca_vida else "pelear"
	if peligro == 0:
		return "tranquilo" if margen > 4.0 else "rapido"
	# Con enemigos y tiempo de sobra, primero pelea; si ya iba o queda poco, va
	if margen > 3.0 and b.get("ayudando", 0) != aliado:
		return "pelear"
	return "rapido"


# Tumbado: va hacia un compañero en pie; si no queda ninguno, se esconde
func bot_pvp_arrastrarse(id, b: Dictionary, delta) -> void:
	if bots_pvp_grid == null:
		bot_pvp_crear_grid()
	var pos: Vector2 = b["pos"]
	var destino = pos
	var cerca_aliado = INF
	var rival = Vector2.ZERO
	var cerca_rival = INF
	for otro in mp.nombres:
		if otro == id or not mp.vivo.get(otro, true) or mp.caido.has(otro):
			continue
		var pp = mp_pos_de(otro)
		if pp.x < -900:
			continue
		var d = pos.distance_to(pp)
		if pvp_es_equipo(otro, id):
			if d < cerca_aliado:
				cerca_aliado = d
				destino = pp
		elif d < cerca_rival:
			cerca_rival = d
			rival = pp
	if cerca_aliado == INF and cerca_rival < INF:
		destino = bot_pvp_cobertura(pos, rival)
	# Se detiene al llegar (a distancia de reanimación o ya a cubierto)
	var margen = 60.0 if cerca_aliado < INF else 12.0
	if pos.distance_to(destino) > margen:
		var dir = bot_pvp_siguiente(pos, destino) - pos
		pos = bot_pvp_mover(pos, dir, velocidad_normal * 0.3 * delta)
		b["mira"] = dir.angle()
	b["pos"] = pos
	mp.pos[id] = pos


func bot_pvp(id, b: Dictionary, delta):
	if mp.caido.has(id):
		bot_pvp_arrastrarse(id, b, delta)
		return
	if not mp.vivo.get(id, true):
		if not b["muerto"]:
			b["muerto"] = true
			b["rev"] = float(PVP_RESPAWN)
		if int(mp.muertes.get(id, 0)) >= PVP_VIDAS:
			return
		b["rev"] -= delta
		if b["rev"] <= 0.0:
			b["muerto"] = false
			b["pos"] = pvp_punto(id)
			b["hp"] = PVP_HP
			b["inv"] = 2.0
			mp.pos[id] = b["pos"]
			pvp_revivir_bot.rpc(id)
		return
	if bots_pvp_grid == null:
		bot_pvp_crear_grid()
	b["inv"] = maxf(float(b["inv"]) - delta, 0.0)
	b["cd"] -= delta

	# Perfil según dificultad: velocidad, reacción, cadencia y error de puntería
	var vel_max = 250.0
	var reaccion = 0.28
	var cadencia = 0.5
	var error = 0.07
	if bots_dificultad == "easy":
		vel_max = 190.0
		reaccion = 0.55
		cadencia = 0.8
		error = 0.18
	elif bots_dificultad == "hard":
		vel_max = 290.0
		reaccion = 0.12
		cadencia = 0.42
		error = 0.03

	var pos: Vector2 = b["pos"]
	var rival_id = 0
	var rival = Vector2.ZERO
	var dist = INF
	var veo = false
	var nota_mejor = INF
	for otro in mp.nombres:
		if otro == id or pvp_es_equipo(otro, id) or not mp.vivo.get(otro, true) or mp.caido.has(otro):
			continue
		var pp = mp_pos_de(otro)
		if pp.x < -900:
			continue
		var d = pos.distance_to(pp)
		var ve = bot_pvp_vision(pos, pp)
		# Prefiere rivales visibles, cercanos y con poca vida
		var nota = d + float(mp.hp.get(otro, PVP_HP)) * 2.0 - (200.0 if ve else 0.0)
		if nota < nota_mejor:
			nota_mejor = nota
			rival_id = otro
			rival = pp
			dist = d
			veo = ve

	# Decide si rescatar a un compañero, seguir peleando o huir
	var aliado = 0
	var huir = false
	var prisa = false
	for otro in mp.caido:
		if otro == id or not pvp_es_equipo(otro, id) or mp_pos_de(otro).x < -900:
			continue
		var plan = bot_pvp_plan_rescate(id, b, pos, otro)
		if plan == "huir":
			huir = true
		elif plan != "pelear":
			aliado = otro
			prisa = plan == "rapido"
			break
	b["ayudando"] = aliado

	var dir = bot_pvp_esquivar(id, pos) if bots_dificultad != "easy" else Vector2.ZERO
	if aliado != 0:
		var pc = mp_pos_de(aliado)
		if pos.distance_to(pc) > PVP_REANIMAR_DIST:
			b["rean"] = 0.0
			if dir == Vector2.ZERO:
				dir = bot_pvp_siguiente(pos, pc) - pos
		else:
			dir = Vector2.ZERO
			b["rean"] = float(b.get("rean", 0.0)) + delta
			if float(b["rean"]) >= PVP_REANIMAR_T:
				b["rean"] = 0.0
				pvp_reanimar.rpc(aliado)
	elif rival_id != 0 and dir == Vector2.ZERO:
		b["t_lado"] -= delta
		if b["t_lado"] <= 0.0:
			b["t_lado"] = randf_range(0.6, 1.5)
			b["lado"] = -float(b["lado"])
		var hacia = (rival - pos).normalized()
		if huir or (int(b["hp"]) <= 30 and bots_dificultad != "easy" and dist > 150.0):
			var refugio = bot_pvp_cobertura(pos, rival)
			if pos.distance_to(refugio) > 20.0:
				dir = bot_pvp_siguiente(pos, refugio) - pos
		elif not veo or dist > 380.0:
			dir = bot_pvp_siguiente(pos, rival) - pos
		else:
			dir = hacia.orthogonal() * float(b["lado"])
			if dist < 220.0:
				dir -= hacia * 1.2
			if not bot_pvp_libre(pos + dir.normalized() * 30.0):
				b["lado"] = -float(b["lado"])

	if aliado != 0:
		if prisa:
			vel_max = velocidad_normal
	else:
		b["rean"] = 0.0
	pos = bot_pvp_mover(pos, dir, vel_max * delta)
	b["pos"] = pos
	mp.pos[id] = pos
	var rematado = pvp_tumbado_cerca(id, pos)
	if rematado != 0 and aliado == 0 and not huir and (not veo or dist > 160.0):
		b["mira"] = (mp_pos_de(rematado) - pos).angle()
		if b["cd"] <= 0.0:
			b["cd"] = PVP_CADENCIA * 1.4
			pvp_rematar.rpc(id, rematado, PVP_CAIDO_T)
		return
	if rival_id == 0:
		return

	# Velocidad estimada del rival, para adelantar el disparo
	var vel_rival = Vector2.ZERO
	if b.get("rival_id", 0) == rival_id and delta > 0.0:
		var nueva = (rival - b.get("rival_pos", rival)) / delta
		if nueva.length() < 500.0:
			vel_rival = b.get("rival_vel", Vector2.ZERO).lerp(nueva, 0.15)
	b["rival_id"] = rival_id
	b["rival_pos"] = rival
	b["rival_vel"] = vel_rival

	var punteria = rival
	if bots_dificultad != "easy":
		punteria = rival + vel_rival * (pos.distance_to(rival) / PVP_VEL_BALA)
		if not bot_pvp_vision(pos, punteria):
			punteria = rival
	b["mira"] = (punteria - pos).angle()
	b["viendo"] = float(b.get("viendo", 0.0)) + delta if bot_pvp_vision(pos, rival) else 0.0
	if float(b["viendo"]) >= reaccion and b["cd"] <= 0.0 and pos.distance_to(rival) < PVP_ALCANCE - 40.0:
		b["cd"] = cadencia * randf_range(1.0, 1.2)
		var tiro = (punteria - pos).normalized().rotated(randf_range(-error, error))
		bot_serial += 1
		var origen = pos + tiro * 32.0
		pvp_crear_bala(id, bot_serial, origen, tiro)
		pvp_disparo_bot.rpc(id, bot_serial, origen, tiro)


@rpc("authority", "call_remote", "reliable")
func pvp_disparo_bot(id: int, serial: int, origen: Vector2, dir: Vector2):
	if mp.get("pvp", false) and mp.en_carrera:
		pvp_crear_bala(id, serial, origen, dir)


@rpc("authority", "call_remote", "reliable")
func pvp_impacto_bot(victima: int, tirador: int, serial: int, hp: int):
	if mp.get("pvp", false):
		pvp_aplicar_impacto(victima, tirador, serial, hp)


@rpc("authority", "call_local", "reliable")
func pvp_revivir_bot(id: int):
	mp.hp[id] = PVP_HP
	mp.vivo[id] = true
	pvp_actualizar_hud()


# ==========================================
# MODO RACE
# ==========================================
# Todos juegan los mismos niveles (misma semilla) y gana quien llega antes a la puerta del último nivel.
@rpc("authority", "call_local", "reliable")
func mp_empezar(semilla: int, meta: int):
	mp.en_carrera = true
	mp.pvp = false
	mp.semilla = semilla
	mp.meta = meta
	mp.espectando = false
	mp.llegada = []
	mp.pos = {}
	mp.intentos = {}
	mp.progreso = {}
	for id in mp.nombres:
		mp.progreso[id] = 1
	mp_en_lobby = false
	mp_congelado = false
	mp_intento = 0
	# Estado limpio de partida
	nivel_actual = 1
	corazones = corazones_max
	tiene_dorado = false
	tiene_linterna = false
	actualizar_corazones()
	texto_nivel.text = t("level") + ": 1"
	var es_tel = mp.dispositivo == "telefono"
	dispositivo_actual = mp.dispositivo
	for boton in get_tree().get_nodes_in_group("botones_tactiles"):
		boton.visible = es_tel
	boton_pausa.visible = es_tel
	if is_instance_valid(mp_capa_resultados):
		mp_capa_resultados.queue_free()
	if is_instance_valid(mp_capa_espectador):
		mp_capa_espectador.queue_free()
	if is_instance_valid(menu_capa):
		menu_capa.queue_free()
	partida_en_curso = true
	generar_mapa_procedural()
	get_tree().paused = false
	mp_crear_hud()
	mp_cuenta_atras()


func mp_cuenta_atras():
	mp_congelado = true
	bots_iniciar()
	if jugador:
		jugador.set_physics_process(false)
	var lbl = Label.new()
	lbl.add_theme_font_size_override("font_size", 120)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(0, 200)
	lbl.size = Vector2(1152, 160)
	lbl.modulate = Color(1, 0.84, 0)
	capa_interfaz.add_child(lbl)
	for n in [3, 2, 1]:
		lbl.text = str(n)
		await get_tree().create_timer(1.0).timeout
		if not mp.en_carrera:
			lbl.queue_free()
			return
	lbl.text = t("mp_go")
	mp_congelado = false
	mp.t0 = Time.get_ticks_msec()
	if jugador and pausa_capa == null:
		jugador.set_physics_process(true)
	await get_tree().create_timer(0.8).timeout
	if is_instance_valid(lbl):
		lbl.queue_free()


func mp_crear_hud():
	if is_instance_valid(mp_lbl_rank):
		mp_lbl_rank.queue_free()
	if is_instance_valid(mp_filas):
		mp_filas.queue_free()
	mp_lbl_rank = Label.new()
	mp_lbl_rank.position = Vector2(905, 2)
	mp_lbl_rank.add_theme_font_size_override("font_size", 44)
	mp_lbl_rank.modulate = Color(1, 0.84, 0)
	capa_interfaz.add_child(mp_lbl_rank)
	mp_filas = Control.new()
	mp_filas.position = Vector2(905, 58)
	mp_filas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_interfaz.add_child(mp_filas)
	mp_actualizar_hud()


func mp_pos_llegada(id) -> int:
	for i in range(mp.llegada.size()):
		if int(mp.llegada[i][0]) == id:
			return i
	return -1


# Tu propio nivel y posición no llegan por red (solo los de los demás): se leen directo del juego
func mp_progreso_de(id) -> int:
	if id == multiplayer.get_unique_id():
		return nivel_actual
	return int(mp.progreso.get(id, 1))


func mp_x_de(id) -> float:
	if id == multiplayer.get_unique_id() and jugador != null:
		return jugador.position.x
	return mp.pos[id].x if mp.pos.has(id) else 0.0


func mp_comparar(a, b) -> bool:
	var la = mp_pos_llegada(a)
	var lb = mp_pos_llegada(b)
	if la >= 0 and lb >= 0:
		return la < lb
	if la >= 0:
		return true
	if lb >= 0:
		return false
	var pa = mp_progreso_de(a)
	var pb = mp_progreso_de(b)
	if pa != pb:
		return pa > pb
	var xa = mp_x_de(a)
	var xb = mp_x_de(b)
	if not is_equal_approx(xa, xb):
		return xa > xb
	return a < b


func mp_ranking() -> Array:
	var ids = mp.nombres.keys()
	ids.sort_custom(mp_comparar)
	return ids


func mp_actualizar_hud():
	if not is_instance_valid(mp_lbl_rank) or not is_instance_valid(mp_filas):
		return
	var rk = mp_ranking()
	mp_lbl_rank.text = "%d/%d" % [rk.find(multiplayer.get_unique_id()) + 1, rk.size()]
	var estado = []
	for id in rk:
		estado.append([id, mp.nombres[id], mp_progreso_de(id), mp_pos_llegada(id)])
	var firma = str([estado, mp.meta])
	if mp_filas.get_meta("firma", "") == firma:
		return
	mp_filas.set_meta("firma", firma)
	for h in mp_filas.get_children():
		h.queue_free()
	var y = 0
	for id in rk:
		var termino = mp_pos_llegada(id) >= 0
		var nivel = mp_progreso_de(id)
		var l = Label.new()
		l.text = str(mp.nombres[id]).left(8) + ("  OK" if termino else "  L%d" % nivel)
		l.add_theme_font_size_override("font_size", 18)
		l.modulate = mp_color(id)
		l.position = Vector2(0, y)
		mp_filas.add_child(l)
		var fondo = ColorRect.new()
		fondo.color = Color(0.2, 0.2, 0.2, 0.8)
		fondo.size = Vector2(150, 5)
		fondo.position = Vector2(0, y + 25)
		fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mp_filas.add_child(fondo)
		var frac = 1.0 if termino else clampf((nivel - 1.0) / float(mp.meta), 0.0, 1.0)
		var barra = ColorRect.new()
		barra.color = mp_color(id)
		barra.size = Vector2(150.0 * frac, 5)
		barra.position = Vector2(0, y + 25)
		barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mp_filas.add_child(barra)
		y += 36


func mp_enviar_posicion():
	if mp.espectando or jugador == null:
		return
	mp_tick += 1
	if mp_tick % 3 == 0:
		mp_posicion.rpc(nivel_actual, mp_intento, jugador.position, accesorio_activo, mod_activo, mirando.angle())
	if mp_tick % 10 == 0:
		mp_actualizar_hud()  # tu puesto y tu nivel se leen de aquí mismo
	# Respaldo fiable del nivel: al cambiar de nivel y cada ~1 s (la posición va por un canal que puede perder paquetes)
	if not mp.get("pvp", false) and (nivel_actual != mp_nivel_enviado or mp_tick % 60 == 0):
		mp_nivel_enviado = nivel_actual
		mp_nivel.rpc(nivel_actual, mp_intento)


@rpc("any_peer", "call_remote", "reliable")
func mp_nivel(nivel: int, intento: int):
	var id = multiplayer.get_remote_sender_id()
	mp.progreso[id] = nivel
	mp.intentos[id] = intento
	mp_actualizar_hud()


@rpc("any_peer", "call_remote", "unreliable_ordered")
func mp_posicion(nivel: int, intento: int, p: Vector2, acc: String = "", mod: String = "base", mira: float = 0.0):
	var id = multiplayer.get_remote_sender_id()
	mp_guardar_aspecto(id, acc, mod, mira)
	mp.progreso[id] = nivel
	mp.intentos[id] = intento
	mp.pos[id] = p


func _process(delta):
	# Aviso visual de vida crítica: con un solo corazón, el rojo late rápidamente.
	# Se dibuja como una capa muy tenue y no modifica la vida ni la lógica de juego.
	var vida_critica = nivel_actual >= nivel_corazones and corazones == 1 and not reiniciando and is_instance_valid(capa_interfaz)
	if vida_critica:
		if not is_instance_valid(pulso_vida_baja):
			pulso_vida_baja = ColorRect.new()
			pulso_vida_baja.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			pulso_vida_baja.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pulso_vida_baja.color = Color(1.0, 0.015, 0.025, 0.0)
			capa_interfaz.add_child(pulso_vida_baja)
		var tempo_pulso = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 19.0)
		pulso_vida_baja.color.a = 0.025 + tempo_pulso * 0.105
		pulso_vida_baja.visible = true
	elif is_instance_valid(pulso_vida_baja):
		pulso_vida_baja.color.a = 0.0
		pulso_vida_baja.visible = false
	if not mp.get("en_carrera", false):
		return
	if mp.get("pvp", false):
		mp_hud_t += delta
		pvp_actualizar_fantasmas(delta)
		if mp_hud_t >= 0.2:
			mp_hud_t = 0.0
			pvp_actualizar_hud()
		return
	mp_actualizar_fantasmas(delta)
	mp_hud_t += delta
	if mp_hud_t >= 0.2:
		mp_hud_t = 0.0
		mp_actualizar_hud()
		if mp.espectando:
			mp_actualizar_espectador()


func mp_fantasma(id) -> Node2D:
	var g = mp_fantasmas.get(id)
	if g == null:
		var color = pvp_color(id) if mp.get("pvp", false) else mp_color(id)
		g = Node2D.new()
		var s = Sprite2D.new()
		s.texture = textura_personaje()
		s.scale = escala_personaje()
		s.modulate = Color(color, 0.55)
		g.add_child(s)
		var n = Label.new()
		n.text = str(mp.nombres.get(id, "?")).left(8)
		n.add_theme_font_size_override("font_size", 14)
		n.position = Vector2(-30, -52)
		n.modulate = color
		g.add_child(n)
		add_child(g)
		mp_fantasmas[id] = g
	return g


# Lo que se ve de cada jugador: su accesorio, el texture pack de su pistola y hacia dónde apunta
func mp_guardar_aspecto(id, acc: String, mod: String, mira: float):
	for clave in ["accesorios", "mods", "miras"]:
		if not mp.has(clave):
			mp[clave] = {}
	mp.accesorios[id] = acc
	mp.mods[id] = mod
	mp.miras[id] = mira


# Dibuja en el fantasma de otro jugador su accesorio y su pistola (con SU texture pack, aunque tú no lo tengas)
func mp_poner_accesorio(g: Node2D, id):
	var acc = str(mp.get("accesorios", {}).get(id, ""))
	var mod = str(mp.get("mods", {}).get(id, "base"))
	var firma = acc + "|" + mod
	if str(g.get_meta("acc", "x")) != firma:
		g.set_meta("acc", firma)
		mp_construir_aspecto(g, acc, mod)
	# La pistola se ve en PVP, y en la carrera solo en los niveles con arma (36 a 40)
	var arma = g.get_node_or_null("ArmaFantasma")
	if arma:
		var nivel_otro = mp_progreso_de(id)
		arma.visible = mp.get("pvp", false) or (nivel_otro >= nivel_armas and nivel_otro <= nivel_jefe)
		var mira = float(mp.get("miras", {}).get(id, 0.0))
		arma.rotation = mira
		arma.scale.y = -1.0 if cos(mira) < 0.0 else 1.0


func mp_construir_aspecto(g: Node2D, acc: String, mod: String):
	# Se quitan del árbol al instante (con queue_free solo, el nombre seguiría ocupado y el nuevo nodo se renombraría)
	for nombre in ["Accesorio", "ArmaFantasma"]:
		var viejo = g.get_node_or_null(nombre)
		if viejo:
			g.remove_child(viejo)
			viejo.queue_free()
	var arma = Node2D.new()
	arma.name = "ArmaFantasma"
	arma.position = Vector2(0, 14 if acc == "pistolas" else 4)
	arma.z_index = 1
	construir_arma_en(arma, mod)
	if acc == "pistolas":
		var segunda = Node2D.new()
		segunda.position = Vector2(0, -28)
		for parte in arma.get_children():
			segunda.add_child(parte.duplicate())
		arma.add_child(segunda)
	g.add_child(arma)
	if acc == "":
		return
	var nodo = Node2D.new()
	nodo.name = "Accesorio"
	if acc == "minero":
		var pico = crear_nodo_pico()
		pico.position = Vector2(36, 4)
		pico.rotation_degrees = 25
		nodo.add_child(pico)
	elif acc == "mochila":
		var m = crear_nodo_mochila()
		m.position = Vector2(-26, 2)
		nodo.add_child(m)
	g.add_child(nodo)


# Fantasmas: los demás jugadores que están en tu mismo nivel
func mp_actualizar_fantasmas(delta):
	var yo = multiplayer.get_unique_id()
	for id in mp.nombres:
		if id == yo:
			continue
		var g = mp_fantasma(id)
		mp_poner_accesorio(g, id)
		# Solo se ve el fantasma si está en tu mismo nivel e intento (el mapa es el mismo). Espectando: solo el que sigues.
		var visible_ = mp.progreso.get(id, 1) == nivel_actual and int(mp.intentos.get(id, 0)) == mp_intento and mp.pos.has(id) and mp.pos[id].y > -900.0 and mp_pos_llegada(id) < 0 and (not mp.espectando or id == mp_seguir)
		g.visible = visible_
		if visible_:
			var objetivo: Vector2 = mp.pos[id]
			if g.position.distance_to(objetivo) > 200.0:
				g.position = objetivo
			else:
				g.position = g.position.lerp(objetivo, clampf(delta * 14.0, 0.0, 1.0))
	for id in mp_fantasmas.keys():
		if not mp.nombres.has(id):
			mp_fantasmas[id].queue_free()
			mp_fantasmas.erase(id)


# Llegaste a la puerta del último nivel de la carrera
func mp_termine():
	if mp.espectando:
		return
	mp.espectando = true
	mp_congelado = true
	if jugador:
		jugador.set_physics_process(false)
		jugador.visible = false
		jugador.collision_layer = 0
		jugador.collision_mask = 0
	var ms = Time.get_ticks_msec() - int(mp.t0)
	if mp.host:
		mp_registrar_llegada(1, ms)
	else:
		mp_llegue.rpc_id(1, ms)
	mp_crear_espectador()


@rpc("any_peer", "call_remote", "reliable")
func mp_llegue(ms: int):
	if mp.host:
		mp_registrar_llegada(multiplayer.get_remote_sender_id(), ms)


func mp_registrar_llegada(id: int, ms: int):
	if mp_pos_llegada(id) >= 0 or not mp.nombres.has(id):
		return
	mp.llegada.append([id, ms])
	mp_recibir_llegada.rpc(mp.llegada)
	mp_revisar_fin()


@rpc("authority", "call_remote", "reliable")
func mp_recibir_llegada(lista: Array):
	mp.llegada = lista


func mp_revisar_fin():
	if not mp.en_carrera:
		return
	if mp.get("pvp", false):
		pvp_revisar_fin()
		return
	# La carrera termina cuando todos los jugadores humanos llegan.
	# Los bots sí aparecen en la clasificación final, aunque no hayan llegado a meta.
	for id in mp.nombres:
		if int(id) > 0 and mp_pos_llegada(id) < 0:
			return
	mp_terminar_carrera()


func mp_terminar_carrera():
	mp_fin.rpc(mp.llegada, mp.nombres)


@rpc("authority", "call_local", "reliable")
func mp_fin(llegada: Array, nombres: Dictionary):
	mp.llegada = llegada
	mp.nombres = nombres
	mp.en_carrera = false
	mp_mostrar_resultados()


func mp_tiempo(ms) -> String:
	var s = float(ms) / 1000.0
	return "%02d:%04.1f" % [int(s / 60.0), fmod(s, 60.0)]


# El que ya llegó solo puede mirar: ve el mapa real del jugador que sigue (con su nivel) y puede cambiar de jugador
var mp_seguir = 0
var mp_vista = [0, -1]
var mp_lbl_siguiendo: Label


func mp_crear_espectador():
	if is_instance_valid(mp_capa_espectador):
		mp_capa_espectador.queue_free()
	mp_seguir = 0
	mp_vista = [0, -1]
	mp_capa_espectador = CanvasLayer.new()
	mp_capa_espectador.layer = 97
	add_child(mp_capa_espectador)
	mp_lbl_espectador = Label.new()
	mp_lbl_espectador.add_theme_font_size_override("font_size", 30)
	mp_lbl_espectador.modulate = Color(1, 0.84, 0)
	mp_lbl_espectador.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mp_lbl_espectador.position = Vector2(250, 2)
	mp_lbl_espectador.size = Vector2(640, 40)
	mp_capa_espectador.add_child(mp_lbl_espectador)
	var barra = ColorRect.new()
	barra.color = Color(0, 0, 0, 0.65)
	barra.position = Vector2(300, 596)
	barra.size = Vector2(552, 48)
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mp_capa_espectador.add_child(barra)
	var izq = crear_boton_en(mp_capa_espectador, "<", 60, 44, 28)
	izq.position = Vector2(304, 598)
	izq.pressed.connect(mp_cambiar_seguido.bind(-1))
	var der = crear_boton_en(mp_capa_espectador, ">", 60, 44, 28)
	der.position = Vector2(788, 598)
	der.pressed.connect(mp_cambiar_seguido.bind(1))
	mp_lbl_siguiendo = Label.new()
	mp_lbl_siguiendo.add_theme_font_size_override("font_size", 26)
	mp_lbl_siguiendo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mp_lbl_siguiendo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mp_lbl_siguiendo.position = Vector2(368, 598)
	mp_lbl_siguiendo.size = Vector2(416, 44)
	mp_capa_espectador.add_child(mp_lbl_siguiendo)
	if mp.lider == multiplayer.get_unique_id():
		var b = crear_boton_en(mp_capa_espectador, t("mp_end_race"), 230, 44, 18)
		b.position = Vector2(20, 598)
		b.pressed.connect(mp_accion.bind("terminar", 0))
	mp_actualizar_espectador()


func mp_rivales_activos() -> Array:
	var lista: Array = []
	var yo = multiplayer.get_unique_id()
	for id in mp_ranking():
		if id != yo and mp.nombres.has(id) and mp_pos_llegada(id) < 0:
			lista.append(id)
	return lista


func mp_cambiar_seguido(dir: int):
	var ids = mp_rivales_activos()
	if ids.is_empty():
		return
	var i = ids.find(mp_seguir)
	mp_seguir = ids[(i + dir + ids.size()) % ids.size()] if i >= 0 else ids[0]
	mp_actualizar_espectador()


func mp_actualizar_espectador():
	if not is_instance_valid(mp_capa_espectador):
		return
	var yo = multiplayer.get_unique_id()
	var puesto = mp_pos_llegada(yo)
	mp_lbl_espectador.text = t("mp_finished") + ("  %d/%d  %s" % [puesto + 1, mp.nombres.size(), mp_tiempo(mp.llegada[puesto][1])] if puesto >= 0 else "")
	# Si el que seguías ya terminó o se fue, pasa al mejor que siga corriendo
	var activos = mp_rivales_activos()
	if not activos.has(mp_seguir):
		mp_seguir = activos[0] if not activos.is_empty() else 0
	if mp_seguir == 0:
		mp_lbl_siguiendo.text = "SIN RIVALES ACTIVOS"
		mp_lbl_siguiendo.modulate = Color(0.75, 0.75, 0.75)
		if is_instance_valid(jugador):
			jugador.visible = false
		return
	var nivel = int(mp.progreso.get(mp_seguir, 1))
	var intento = int(mp.intentos.get(mp_seguir, 0))
	mp_lbl_siguiendo.text = "%s  -  %s %d" % [str(mp.nombres.get(mp_seguir, "?")).left(14), t("level"), nivel]
	mp_lbl_siguiendo.modulate = mp_color(mp_seguir)
	# Mostramos el mismo mapa que está jugando ese jugador (misma semilla, mismo nivel e intento)
	if mp_vista[0] != nivel or mp_vista[1] != intento:
		mp_vista = [nivel, intento]
		nivel_actual = nivel
		mp_intento = intento
		texto_nivel.text = t("level") + ": " + str(nivel)
		mp_generar_vista.call_deferred()
	# Sin oscuridad ni linterna: el espectador ve todo
	oscuridad.color = Color(1, 1, 1)
	if luz_jugador:
		luz_jugador.enabled = false
	if jugador:
		jugador.visible = false
	texto_memoria.visible = false


func mp_generar_vista():
	if mp.espectando and mp.en_carrera:
		generar_mapa_procedural()


func mp_mostrar_resultados():
	get_tree().paused = true
	if is_instance_valid(pausa_capa):
		pausa_capa.queue_free()
		pausa_capa = null
	if is_instance_valid(mp_capa_espectador):
		mp_capa_espectador.queue_free()
	mp_capa_resultados = CanvasLayer.new()
	mp_capa_resultados.layer = 110
	mp_capa_resultados.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(mp_capa_resultados)
	var fondo = ColorRect.new()
	fondo.color = Color(0, 0, 0, 1)
	mp_capa_resultados.add_child(fondo)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centro = CenterContainer.new()
	mp_capa_resultados.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var caja = VBoxContainer.new()
	caja.add_theme_constant_override("separation", 12)
	centro.add_child(caja)
	var titulo = Label.new()
	titulo.text = t("mp_results")
	titulo.add_theme_font_size_override("font_size", 60)
	titulo.modulate = Color(0, 0.6, 1)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(titulo)
	var yo = multiplayer.get_unique_id()
	var puesto = 1
	for entrada in mp.llegada:
		var id = int(entrada[0])
		var l = Label.new()
		l.text = "%d.  %s    %s" % [puesto, str(mp.nombres.get(id, "?")), mp_tiempo(entrada[1])]
		l.add_theme_font_size_override("font_size", 34 if id == yo else 28)
		l.modulate = Color(1, 0.84, 0) if puesto == 1 else mp_color(id)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caja.add_child(l)
		puesto += 1
	for id in mp_ranking():
		if mp_pos_llegada(id) < 0:
			var l2 = Label.new()
			var nivel_final_bot = int(mp.progreso.get(id, 1))
			l2.text = "-.  %s    L%d · %s" % [str(mp.nombres[id]), nivel_final_bot, t("mp_dnf")]
			l2.add_theme_font_size_override("font_size", 24)
			l2.modulate = mp_color(id)
			l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			caja.add_child(l2)
	var volver = crear_boton_en(caja, t("mp_back_lobby"), 420, 70, 30)
	volver.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	volver.pressed.connect(mp_volver_a_sala)
	var salir = crear_boton_en(caja, t("mp_leave"), 300, 60, 26)
	salir.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	salir.pressed.connect(mp_salir)
	volver.grab_focus.call_deferred()


# Vuelve a la sala: se recarga la escena (limpia) y mp_preparar() abre el lobby otra vez
func mp_volver_a_sala():
	mp.en_carrera = false
	mp.espectando = false
	partida_en_curso = false
	_volver_al_menu()


func crear_boton_menu(texto: String) -> Button:
	var boton = Button.new()
	boton.text = texto
	boton.custom_minimum_size = Vector2(320, 80)
	boton.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	boton.add_theme_font_size_override("font_size", 40)
	menu_caja.add_child(boton)
	configurar_boton_animado(boton)
	return boton


# Velocidad según el nivel: 220 del 11 al 15 y del 21 al 25, 300 en el resto (en PC y teléfono)
func actualizar_velocidad():
	var tramo_lento_1 = nivel_actual >= nivel_lento_desde and nivel_actual <= nivel_lento_hasta
	var tramo_lento_2 = nivel_actual >= nivel_lento2_desde and nivel_actual <= nivel_lento2_hasta
	# En la opción de teléfono también va más lento en los niveles con fuego (31 a 35 y los nuevos 41 a 45)
	var fuego_en_telefono = (dispositivo_actual == "telefono" or dispositivo_actual == "laptop") and nivel_actual >= nivel_fuego and (nivel_actual < nivel_armas or nivel_actual >= nivel_slime2)
	if tramo_lento_1 or tramo_lento_2 or fuego_en_telefono:
		velocidad_jugador = velocidad_lenta
	else:
		velocidad_jugador = velocidad_normal
	# Pistolas dobles en PVP: te mueves un 15 % más rápido
	if mp.get("pvp", false) and mp.get("en_carrera", false) and accesorio_activo == "pistolas":
		velocidad_jugador *= 1.15
	# Derribado en PVP: te arrastras despacio
	if mp.get("pvp", false) and pvp_caido:
		velocidad_jugador *= 0.3
	if jugador:
		jugador.set("velocidad", velocidad_jugador)


# El dispositivo solo decide si se muestran los botones táctiles
func _elegir_dispositivo(dispositivo: String):
	# Los botones táctiles solo se ven en la versión de teléfono
	for boton in get_tree().get_nodes_in_group("botones_tactiles"):
		boton.visible = dispositivo == "telefono"

	boton_pausa.visible = dispositivo == "telefono"
	dispositivo_actual = dispositivo

	run_limpia = true  # partida nueva: empieza limpia (si cargas una guardada, se lee de ella)
	# Si hay una partida guardada con este mismo dispositivo, se pregunta si quieres cargarla
	if existe_partida_guardada(dispositivo):
		preguntar_cargar_partida()
	else:
		iniciar_juego()


# Pregunta (en inglés) si se carga la partida guardada
func preguntar_cargar_partida():
	limpiar_menu()
	var archivo = ConfigFile.new()
	archivo.load(ARCHIVO_PARTIDA)
	var nivel_guardado = int(archivo.get_value("partida", "nivel", 1))

	crear_etiqueta_menu(t("load_save"), 56, Color(0, 0.6, 1))
	crear_etiqueta_menu(t("saved_level") % nivel_guardado, 26, Color(0.6, 0.6, 0.6))

	var si = crear_boton_menu(t("yes"))
	si.pressed.connect(_on_cargar_si)
	var no = crear_boton_menu(t("no"))
	no.pressed.connect(iniciar_juego)
	crear_flecha_volver(_on_jugar_pulsado)
	si.grab_focus.call_deferred()


func _on_cargar_si():
	cargar_partida()
	iniciar_juego()


# Cierra el menú y empieza a jugar
func iniciar_juego():
	menu_capa.queue_free()
	partida_en_curso = true
	# 1 de cada 100 partidas: puerta dorada arriba del nivel 1 (mod The TRIPLE K)
	puerta_k_entrando = false
	puerta_k_activa = (not kkk_desbloqueado) and randi() % 100 == 0 and not mp.get("en_carrera", false) and not mp.get("pvp", false)
	# Puerta roja (accesorio Mochila): sale cada 1 a 10 partidas, mientras no la hayas encontrado
	puerta_roja_entrando = false
	puerta_roja_activa = false
	if not logro_mochila and not puerta_k_activa and not mp.get("en_carrera", false):
		partidas_para_roja -= 1
		if partidas_para_roja <= 0:
			puerta_roja_activa = true
			partidas_para_roja = randi_range(1, 10)
		guardar_logros()
	# Regeneramos el nivel para que ya use el mod elegido (y el nivel cargado)
	generar_mapa_procedural()
	get_tree().paused = false


# ==========================================
# CORAZONES (solo activos desde el nivel 11)
# ==========================================
func crear_corazones_interfaz():
	contenedor_corazones = Node2D.new()
	capa_interfaz.add_child(contenedor_corazones)
	# 3 corazones rojos + 1 dorado oculto hasta que lo consigas en el nivel 10
	for i in range(4):
		var corazon = crear_corazon(Vector2(45 + i * 45, 105))
		contenedor_corazones.add_child(corazon)
		corazones_visuales.append(corazon)
	corazones_visuales[3].visible = false
	contenedor_corazones.visible = false


func crear_corazon(centro: Vector2) -> Polygon2D:
	var p = Polygon2D.new()
	var puntos = PackedVector2Array()
	for i in range(40):
		var t = TAU * i / 40.0
		var x = 16 * pow(sin(t), 3)
		var y = -(13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t))
		puntos.append(Vector2(x, y) * 1.2)
	p.polygon = puntos
	p.position = centro
	p.color = Color(1, 0.1, 0.1)
	return p


func actualizar_corazones():
	for i in range(corazones_max):
		if i < corazones:
			if i == 3:
				corazones_visuales[i].color = Color(1, 0.84, 0)  # corazón dorado
			else:
				corazones_visuales[i].color = Color(1, 0.1, 0.1)
		else:
			corazones_visuales[i].color = Color(0.25, 0.25, 0.25)


func _physics_process(delta):
	if mp.get("en_carrera", false):
		mp_enviar_posicion()
		if mp.get("host", false):
			bots_procesar(delta)
		if mp.get("pvp", false):
			pvp_procesar(delta)
			return
		if mp.espectando:
			return
	# Niveles 26 a 35 (y los nuevos 41 a 45): bloques slime
	if nivel_actual >= nivel_slime:
		procesar_slime(delta)

	# Niveles nuevos 41 a 45: romper paredes cuando el slime ya se gastó
	if nivel_actual >= nivel_slime2 or accesorio_activo == "minero":
		procesar_romper(delta)

	# Niveles 36 a 40: pistola, dash y jefe
	if nivel_actual >= nivel_armas:
		procesar_armas(delta)

	# Niveles 21 a 25: durante unos segundos se ve todo el mapa para memorizarlo
	if tiempo_revelado > 0:
		tiempo_revelado -= delta
		if tiempo_revelado <= 0:
			oscuridad.color = Color(0, 0, 0)  # vuelve la oscuridad
			texto_memoria.visible = false
		else:
			texto_memoria.text = t("memorize") % tiempo_revelado

	# Cuenta regresiva de invencibilidad + parpadeo del personaje
	if tiempo_invulnerable > 0:
		tiempo_invulnerable -= delta
		if tiempo_invulnerable <= 0:
			terminar_invencibilidad()
		else:
			texto_invencible.text = t("invincible") % tiempo_invulnerable
			if jugador:
				var visible_ahora = int(tiempo_invulnerable * 8) % 2 == 0
				jugador.modulate = Color(1, 1, 1, 1.0 if visible_ahora else 0.2)

	# Tras generar un nivel esperamos unos pasos de física antes de revisar daño
	if frames_gracia > 0:
		frames_gracia -= 1
		return

	# Solo desde el nivel 11: revisamos si el jugador toca un bloque rojo
	# (mientras sales disparado por un slime vuelas por encima y no recibes daño)
	# (durante el dash también eres invencible)
	if nivel_actual < nivel_corazones or jugador == null or tiempo_invulnerable > 0 or reiniciando or debug_activo or impulsando or dash_activo > 0:
		return
	for rojo in rojos_cache:
		# La caché puede conservar referencias a bloques eliminados al cambiar de nivel.
		# Validamos la instancia antes de llamar métodos de Node/Area2D.
		if not is_instance_valid(rojo):
			continue
		if rojo.is_queued_for_deletion():
			continue
		if not (rojo is Area2D):
			continue
		if jugador in rojo.get_overlapping_bodies():
			recibir_dano()
			return


func mostrar_flash_visual(color: Color, intensidad: float = 0.18):
	if not is_instance_valid(capa_interfaz):
		return
	if not is_instance_valid(flash_visual):
		flash_visual = ColorRect.new()
		flash_visual.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		flash_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flash_visual.color = Color(1, 0.12, 0.12, 0.0)
		capa_interfaz.add_child(flash_visual)
	if is_instance_valid(flash_visual_tween):
		flash_visual_tween.kill()
	flash_visual.color = Color(color.r, color.g, color.b, intensidad)
	flash_visual_tween = create_tween()
	flash_visual_tween.tween_property(flash_visual, "color:a", 0.0, 0.70).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func recibir_dano():
	mostrar_flash_visual(Color(1.0, 0.12, 0.12), 0.16)
	run_limpia = false  # cualquier daño arruina el premio de las pistolas dobles
	# Sticky situation: cualquier daño en los niveles con slimes reinicia la racha
	if en_nivel_con_slimes():
		racha_slime = 0
	# Hitbox master: en los niveles 11 a 15 cuenta perder un corazón ROJO.
	# Perder el dorado (el 4.º corazón) no cuenta.
	if nivel_actual >= nivel_lento_desde and nivel_actual <= nivel_lento_hasta and corazones <= 3:
		dano_en_rojos = true
	# Hitbox master II: lo mismo en los niveles 21 a 25. Con 4 corazones el golpe se lo lleva
	# el dorado, así que no cuenta como daño; solo cuenta perder uno de los 3 rojos.
	if nivel_actual >= nivel_memoria and nivel_actual <= nivel_lento2_hasta and corazones <= 3:
		dano_en_rojos2 = true
	corazones -= 1
	actualizar_corazones()

	if corazones <= 0:
		# Checkpoint del nivel 40: si caes durante la pelea, reapareces
		# directamente en el jefe, que se genera de nuevo con toda su vida.
		# La generación detecta "reiniciando" y restaura los corazones + invencibilidad.
		if nivel_actual == nivel_jefe:
			nivel_actual = nivel_jefe
		elif nivel_actual >= nivel_slime2:
			nivel_actual = nivel_slime2  # los niveles nuevos (41 a 45) reinician en el 41
		elif nivel_actual >= nivel_armas:
			nivel_actual = nivel_armas
		elif nivel_actual >= nivel_slime:
			nivel_actual = nivel_slime
		elif nivel_actual >= nivel_memoria:
			nivel_actual = nivel_memoria
		else:
			nivel_actual = nivel_corazones
		texto_nivel.text = t("level") + ": " + str(nivel_actual)
		reiniciando = true
		terminar_invencibilidad()
		generar_mapa_procedural.call_deferred()
		return

	# 3 segundos de invencibilidad con contador y parpadeo
	tiempo_invulnerable = 3.0
	texto_invencible.visible = true


func terminar_invencibilidad():
	tiempo_invulnerable = 0.0
	texto_invencible.visible = false
	if jugador:
		jugador.modulate = Color(1, 1, 1, 1)


# Mensaje corto arriba en pantalla (2 segundos)
func mostrar_mensaje(texto: String, color: Color, x: float):
	texto_warning.text = texto
	texto_warning.position = Vector2(x, 25)
	texto_warning.modulate = color
	texto_warning.visible = true
	await get_tree().create_timer(2.0).timeout
	if texto_warning.text == texto:
		texto_warning.text = t("warning")
		texto_warning.position = Vector2(480, 25)
		texto_warning.modulate = Color(1, 0.8, 0)
		texto_warning.visible = nivel_actual == 10


# ==========================================
# GENERADOR DE CAMINO PREHECHO (distinto en cada nivel)
# ==========================================
# Devuelve un Array con la altura (fila) del camino en cada columna.
func generar_alturas() -> Array:
	var alturas = []
	var intentos = 0
	while true:
		alturas = []
		for x in range(columnas - 1):  # columnas 0..16
			alturas.append(5)
		for x in range(2, columnas - 2):  # columnas 2..15 aleatorias
			alturas[x] = randi_range(1, filas - 2)
		intentos += 1
		# Cuenta los giros: el camino nunca debe ser recto
		var cambios = 0
		for x in range(1, columnas - 1):
			if alturas[x] != alturas[x - 1]:
				cambios += 1
		# Debe tener giros y ser diferente al camino del nivel anterior
		if cambios >= 5 and alturas != ultimo_camino:
			break
		if intentos > 200:
			break
	return alturas


# Agrega una celda al camino (guardando también el orden de recorrido)
func agregar_camino(camino: Dictionary, orden: Array, pos: Vector2i):
	if not camino.has(pos):
		camino[pos] = true
		orden.append(pos)


func generar_mapa_procedural():
	# Evita conservar referencias a peligros del nivel anterior.
	rojos_cache.clear()
	# Limpiamos todo lo del nivel anterior
	for pared in get_tree().get_nodes_in_group("paredes"):
		pared.queue_free()
	for rojo in get_tree().get_nodes_in_group("rojos"):
		rojo.queue_free()
	for dorado in get_tree().get_nodes_in_group("dorados"):
		dorado.queue_free()
	for negro in get_tree().get_nodes_in_group("negros"):
		negro.queue_free()
	for linterna in get_tree().get_nodes_in_group("linternas"):
		linterna.queue_free()
	for slime in get_tree().get_nodes_in_group("slimes"):
		slime.queue_free()
	for pasa in get_tree().get_nodes_in_group("pasas"):
		pasa.queue_free()
	for flecha in get_tree().get_nodes_in_group("flechas"):
		flecha.queue_free()
	for k in get_tree().get_nodes_in_group("kkk"):
		k.queue_free()
	reiniciar_slime()
	reiniciar_armas()
	hay_secreto = false
	spawn_libre = Vector2.ZERO
	picados_nivel = 0

	# Nuevo nivel / reaparición: sin invencibilidad pendiente y daño activado de nuevo
	var venia_de_muerte = reiniciando
	# Carrera multijugador: la semilla hace que todos tengan el mismo nivel
	if mp.get("en_carrera", false):
		if venia_de_muerte:
			mp_intento += 1
		seed(int(mp.semilla) + nivel_actual * 7919 + mp_intento * 104729)
	reiniciando = false
	frames_gracia = 5
	terminar_invencibilidad()
	if venia_de_muerte:
		# Reaparición: corazones completos y 3 s de invencibilidad
		corazones = corazones_max
		actualizar_corazones()
		tiempo_invulnerable = 3.0
		texto_invencible.visible = true

	# Los niveles 26 a 35 (slime) tienen luz normal: no hay linterna.
	# Los niveles nuevos 41 a 45 vuelven a ser oscuros (slime + oscuridad + fuego).
	var es_oscuro = nivel_es_oscuro()
	var es_memoria = nivel_actual >= nivel_memoria

	# Al empezar el nivel 11 (o reaparecer en él) empieza el intento de Hitbox master
	if nivel_actual == nivel_corazones:
		dano_en_rojos = false
	# Al empezar el nivel 21 (o reaparecer en él) empieza el intento de Hitbox master II
	if nivel_actual == nivel_memoria:
		dano_en_rojos2 = false

	# Al entrar a los niveles de memoria (21), de slime (26), de armas (36) y a los nuevos (41) los corazones se reinician
	if nivel_actual == nivel_memoria or nivel_actual == nivel_slime or nivel_actual == nivel_armas or nivel_actual == nivel_slime2:
		corazones = corazones_max
		actualizar_corazones()

	# En cada nivel oscuro hay que volver a encontrar la linterna
	tiene_linterna = false
	tiempo_revelado = 0.0
	texto_memoria.visible = false
	oscuridad.color = Color(0, 0, 0) if es_oscuro else Color(1, 1, 1)

	# Los corazones solo se ven desde el nivel 11
	contenedor_corazones.visible = nivel_actual >= nivel_corazones

	# El cartel WARNING solo se ve en el nivel 10
	texto_warning.visible = nivel_actual == 10

	# NIVELES 26 A 35: mapa especial con slimes y bloques fantasma
	texto_tutorial.visible = false
	puerta.visible = true
	puerta.set_deferred("monitoring", true)
	tutorial_dash_activo = false
	# (los niveles 36 a 39 usan el generador normal de bloques rojos; el 40 es el jefe)
	if nivel_actual >= nivel_slime and nivel_actual < nivel_armas:
		if nivel_actual == nivel_slime:
			generar_nivel_slime()  # el 26 es el tutorial y siempre es igual
		else:
			puerta.position = Vector2((columnas - 1) * tamaño_bloque, 5 * tamaño_bloque)
			generar_nivel_slime_libre()  # del 27 al 35: slimes que disparan hacia los 4 lados
		terminar_generacion()
		return
	# NIVELES NUEVOS 41 A 45: slimes de 1 solo uso, oscuridad y fuego
	if nivel_actual >= nivel_slime2:
		# La puerta vuelve a su sitio (en el nivel 40 se movió a donde murió el jefe)
		puerta.position = Vector2((columnas - 1) * tamaño_bloque, 5 * tamaño_bloque)
		generar_nivel_slime_libre()
		terminar_generacion()
		return
	if nivel_actual == 39:
		generar_nivel_dash()
		terminar_generacion()
		return
	if nivel_actual == nivel_jefe:
		generar_nivel_jefe()
		terminar_generacion()
		return

	# Matriz virtual (0 = libre, 1 = pared normal, 2 = bloque rojo,
	# 3 = pared traspasable, 4 = bloque negro)
	var mapa_virtual = []
	for x in range(columnas):
		var fila_virtual = []
		for y in range(filas):
			fila_virtual.append(0)
		mapa_virtual.append(fila_virtual)

	var camino_prehecho = {}
	var camino_orden = []

	# Camino recto en los niveles 10, 15, 20 y 25 (la puerta siempre está abierta)
	var camino_recto = nivel_actual >= 10 and nivel_actual % 5 == 0
	if camino_recto:
		var ultima_col = columnas - 1
		for x in range(ultima_col + 1):
			agregar_camino(camino_prehecho, camino_orden, Vector2i(x, 5))
	else:
		# Camino serpenteante, distinto al del nivel anterior
		var alturas = generar_alturas()
		ultimo_camino = alturas.duplicate()

		agregar_camino(camino_prehecho, camino_orden, Vector2i(0, 5))
		for x in range(1, columnas - 1):  # columnas 1..16
			var y_ini = alturas[x - 1]
			var y_fin = alturas[x]
			var paso = 1 if y_fin >= y_ini else -1
			var y = y_ini
			while true:
				agregar_camino(camino_prehecho, camino_orden, Vector2i(x, y))
				if y == y_fin:
					break
				y += paso
		agregar_camino(camino_prehecho, camino_orden, Vector2i(columnas - 1, 5))

	# Niveles con rojos (11 al 15 y 21 al 25): tramos estrechos totalmente rodeados de rojo
	var con_rojos = nivel_actual >= nivel_corazones and (not es_oscuro or es_memoria)
	var forzadas_rojas = {}
	if con_rojos and not camino_recto:
		var cantidad_tramos = min(2 + (nivel_actual - nivel_corazones), 6)  # 11 -> 2 ... 14 -> 5, máximo 6
		for t in range(cantidad_tramos):
			var largo = randi_range(4, 6)
			var inicio = randi_range(3, max(3, camino_orden.size() - largo - 3))
			var fin = min(inicio + largo, camino_orden.size() - 3)
			for i in range(inicio, fin):
				var c = camino_orden[i]
				for dx in range(-1, 2):
					for dy in range(-1, 2):
						var v = Vector2i(c.x + dx, c.y + dy)
						if not camino_prehecho.has(v):
							forzadas_rojas[v] = true

	# Probabilidad de que una celda pegada al camino sea roja
	var prob_rojo_cerca = 0.45
	if es_memoria:
		prob_rojo_cerca = 0.6
	if nivel_actual == 15 or nivel_actual == 25:
		prob_rojo_cerca = 0.85

	# Relleno de la pantalla (el camino siempre queda libre)
	var densidad_random = min(0.55 + (nivel_actual * 0.02), 0.75)
	for x in range(columnas):
		for y in range(filas):
			var pos = Vector2i(x, y)
			if camino_prehecho.has(pos):
				continue

			# Rojos lejos del inicio y de la puerta
			var rojo_permitido = x >= 3 and x <= columnas - 3

			var pegada_al_camino = false
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					if camino_prehecho.has(Vector2i(x + dx, y + dy)):
						pegada_al_camino = true

			if es_oscuro and not es_memoria:
				# Camino de 1 celda de ancho: no hay forma de rodear los bloques negros
				if pegada_al_camino or randf() < densidad_random:
					mapa_virtual[x][y] = 1
			elif con_rojos:
				if pegada_al_camino:
					# Alrededor del camino no queda espacio libre: solo rojo o pared
					if rojo_permitido and (forzadas_rojas.has(pos) or randf() < prob_rojo_cerca):
						mapa_virtual[x][y] = 2
					else:
						mapa_virtual[x][y] = 1
				elif randf() < densidad_random:
					# Resto de la pantalla: mezcla de paredes normales y rojos
					if rojo_permitido and randf() < 0.25:
						mapa_virtual[x][y] = 2
					else:
						mapa_virtual[x][y] = 1
			else:
				if randf() < densidad_random:
					mapa_virtual[x][y] = 1

	# NIVEL 10: bloque traspasable (parece pared normal) que esconde un pasillo
	# hacia el corazón dorado
	# El corazón dorado siempre aparece; el logro "Gold" solo se da la primera vez
	if nivel_actual == 10 and not tiene_dorado:
		var sx = randi_range(4, 13)
		var pasillo = [Vector2i(sx, 4), Vector2i(sx, 3), Vector2i(sx, 2), Vector2i(sx, 1)]
		# Rodeamos el pasillo con paredes sólidas para que la única entrada sea el bloque traspasable
		for c in pasillo:
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					var v = Vector2i(c.x + dx, c.y + dy)
					if v.x < 0 or v.x >= columnas or v.y < 0 or v.y >= filas:
						continue
					if pasillo.has(v) or camino_prehecho.has(v):
						continue
					mapa_virtual[v.x][v.y] = 1
		for c in pasillo:
			mapa_virtual[c.x][c.y] = 0
		mapa_virtual[sx][4] = 3  # 3 = pared traspasable
		crear_corazon_dorado(Vector2i(sx, 1))
		hay_secreto = true
		celda_secreta = Vector2i(sx, 4)

	# NIVELES OSCUROS: linterna en el camino y bloques negros que tapan el camino
	# más adelante (solo se pueden pasar con la linterna)
	if es_oscuro:
		# La linterna está lejos del inicio (más o menos a la mitad del camino)
		var idx_linterna = clampi(int(camino_orden.size() * 0.55), 8, camino_orden.size() - 10)
		crear_linterna(camino_orden[idx_linterna])

		var cantidad_negros = 3 if camino_recto else min(2 + (nivel_actual - nivel_oscuridad), 5)  # 16 -> 2 ... máximo 5
		var disponibles = range(idx_linterna + 3, camino_orden.size() - 3)
		disponibles.shuffle()
		for i in range(min(cantidad_negros, disponibles.size())):
			var c = camino_orden[disponibles[i]]
			mapa_virtual[c.x][c.y] = 4

		# Siempre hay un bloque negro justo enfrente de la puerta: sin linterna no se puede llegar a ella
		mapa_virtual[columnas - 2][5] = 4

	# Pintamos paredes, bloques rojos y bloques negros
	for x in range(columnas):
		for y in range(filas):
			if mapa_virtual[x][y] == 1:
				colocar_pared(x, y)
			elif mapa_virtual[x][y] == 2:
				colocar_bloque_rojo(x, y)
			elif mapa_virtual[x][y] == 3:
				colocar_pared(x, y, true)
			elif mapa_virtual[x][y] == 4:
				crear_bloque_negro(x, y)

	# Niveles 36 a 39: slimes pequeños sobre el camino
	if nivel_actual >= nivel_armas:
		crear_enemigos_slime(camino_orden)

	terminar_generacion()


# Final común de todos los niveles: jugador, luz, velocidad y debug
# MOD MINERO: un pico dibujado al lado del personaje (se ve solo con el mod activo)
func actualizar_pico():
	if jugador == null:
		return
	var pico = jugador.get_node_or_null("Pico")
	if accesorio_activo != "minero":
		if pico:
			pico.queue_free()
		return
	if pico:
		return
	pico = crear_nodo_pico()
	pico.name = "Pico"
	pico.position = Vector2(36, 4)
	pico.rotation_degrees = 25
	pico.z_index = 2
	jugador.add_child(pico)


# El dibujo del pico (lo usan tu personaje y los fantasmas de los demás jugadores)
func crear_nodo_pico() -> Node2D:
	var pico = Node2D.new()
	var mango = Polygon2D.new()
	mango.polygon = PackedVector2Array([Vector2(-3, -16), Vector2(3, -16), Vector2(3, 24), Vector2(-3, 24)])
	mango.color = Color(0.55, 0.35, 0.15)
	pico.add_child(mango)
	var cabeza = Polygon2D.new()
	cabeza.polygon = PackedVector2Array([
		Vector2(-20, -8), Vector2(-12, -17), Vector2(0, -21), Vector2(12, -17), Vector2(20, -8),
		Vector2(15, -8), Vector2(9, -13), Vector2(0, -15), Vector2(-9, -13), Vector2(-15, -8)])
	cabeza.color = Color(0.75, 0.8, 0.85)
	pico.add_child(cabeza)
	return pico


# El pico da un golpe cuando rompes un bloque
func animar_pico():
	if jugador == null:
		return
	var pico = jugador.get_node_or_null("Pico")
	if pico == null:
		return
	var tw = create_tween()
	tw.tween_property(pico, "rotation_degrees", 80.0, 0.08)
	tw.tween_property(pico, "rotation_degrees", 25.0, 0.18)


# Puerta dorada del nivel 1: solo aparece la puerta dorada arriba (acostada) y la azul desaparece; lo demás es normal
func preparar_puerta_k():
	if nivel_actual != 1 or not puerta_k_activa:
		return
	# Un camino libre: la fila de arriba y la columna de salida quedan sin paredes
	var col = randi_range(5, columnas - 4)
	for pared in get_tree().get_nodes_in_group("paredes"):
		var celda = Vector2i(floori((pared.position.x + 1.0) / tamaño_bloque), floori((pared.position.y + 1.0) / tamaño_bloque))
		if celda.y == 0 or (celda.x == 1 and celda.y <= 5) or (celda.x == col and celda.y <= 1):
			pared.queue_free()
	# La puerta dorada, pegada al techo
	var pk = Area2D.new()
	pk.add_to_group("kkk")
	var gr = ColorRect.new()
	gr.size = Vector2(64, 32)  # como la puerta azul (32x64) pero acostada
	gr.color = Color(1, 0.84, 0)
	pk.add_child(gr)
	var cs = CollisionShape2D.new()
	var forma = RectangleShape2D.new()
	forma.size = Vector2(64, 32)
	cs.shape = forma
	cs.position = Vector2(32, 16)
	pk.add_child(cs)
	pk.position = Vector2(col * tamaño_bloque, 0)
	pk.body_entered.connect(_on_puerta_k_tocada)
	add_child(pk)
	# Con la dorada, la puerta azul no está
	puerta.visible = false
	puerta.set_deferred("monitoring", false)


# Mod The TRIPLE K: el fondo de Godot se cambia por un fondo gris con K en triángulos
func actualizar_aspecto_k():
	for n in get_tree().get_nodes_in_group("fondo_k_mod"):
		n.queue_free()
	var es_k = mod_activo == "kkk"
	if not es_k:
		return
	var fondo = Node2D.new()
	fondo.add_to_group("fondo_k_mod")
	fondo.z_index = -30
	add_child(fondo)
	var gris = ColorRect.new()
	gris.color = Color(0.5, 0.5, 0.5)
	gris.size = Vector2(columnas * tamaño_bloque, filas * tamaño_bloque)
	fondo.add_child(gris)
	for cy in range(5):
		for cx in range(6):
			var ox = cx * 192 + 96
			var oy = cy * 128 + 12
			for off in [Vector2(0, 0), Vector2(-28, 48), Vector2(28, 48)]:
				var l = Label.new()
				l.text = "K"
				l.add_theme_font_size_override("font_size", 44)
				l.modulate = Color(0.3, 0.3, 0.3)
				l.position = Vector2(ox + off.x - 16, oy + off.y)
				fondo.add_child(l)


# Puerta roja del nivel 1: acostada abajo; la azul desaparece. Al entrar desbloqueas el accesorio Mochila
func preparar_puerta_roja():
	if nivel_actual != 1 or not puerta_roja_activa:
		return
	var col = randi_range(5, columnas - 4)
	for pared in get_tree().get_nodes_in_group("paredes"):
		var celda = Vector2i(floori((pared.position.x + 1.0) / tamaño_bloque), floori((pared.position.y + 1.0) / tamaño_bloque))
		if celda.y == filas - 1 or (celda.x == 1 and celda.y >= 5) or (celda.x == col and celda.y >= filas - 2):
			pared.queue_free()
	var pr = Area2D.new()
	pr.add_to_group("kkk")
	var gr = ColorRect.new()
	gr.size = Vector2(64, 32)
	gr.color = Color(0.85, 0.1, 0.1)
	pr.add_child(gr)
	var cs = CollisionShape2D.new()
	var forma = RectangleShape2D.new()
	forma.size = Vector2(64, 32)
	cs.shape = forma
	cs.position = Vector2(32, 16)
	pr.add_child(cs)
	pr.position = Vector2(col * tamaño_bloque, filas * tamaño_bloque - 32)
	pr.body_entered.connect(_on_puerta_roja_tocada)
	add_child(pr)
	puerta.visible = false
	puerta.set_deferred("monitoring", false)


func _on_puerta_roja_tocada(body):
	if body != jugador or puerta_roja_entrando:
		return
	puerta_roja_entrando = true
	puerta_roja_activa = false
	logro_mochila = true
	guardar_logros()
	Engine.set_meta("mochila_secreto", true)
	_volver_al_menu.call_deferred()


# Mochila: se dibuja pegada al personaje y a los fantasmas que la llevan
func crear_nodo_mochila() -> Node2D:
	var m = Node2D.new()
	var cuerpo = Polygon2D.new()
	cuerpo.polygon = PackedVector2Array([Vector2(-8, -13), Vector2(8, -13), Vector2(8, 13), Vector2(-8, 13)])
	cuerpo.color = Color(0.55, 0.3, 0.12)
	m.add_child(cuerpo)
	var bolsillo = Polygon2D.new()
	bolsillo.polygon = PackedVector2Array([Vector2(-6, 2), Vector2(6, 2), Vector2(6, 11), Vector2(-6, 11)])
	bolsillo.color = Color(0.35, 0.18, 0.07)
	m.add_child(bolsillo)
	return m


func actualizar_mochila_visual():
	if jugador == null:
		return
	var m = jugador.get_node_or_null("Mochila")
	if accesorio_activo != "mochila":
		if m:
			jugador.remove_child(m)
			m.queue_free()
		return
	if m:
		return
	m = crear_nodo_mochila()
	m.name = "Mochila"
	m.position = Vector2(-33, 2)
	m.z_index = 2
	jugador.add_child(m)


# Sándwich (con la mochila, cada 20 niveles): 4 s de invencibilidad y +1 corazón. Tecla Q o botón S
func actualizar_sandwich_hud():
	var tiene = accesorio_activo == "mochila" and sandwiches > 0
	if texto_sandwich:
		texto_sandwich.visible = tiene
		texto_sandwich.text = t("sandwich_hud") % sandwiches
	if boton_sandwich:
		boton_sandwich.visible = accesorio_activo == "mochila" and dispositivo_actual == "telefono"


# Mochila (tecla E o botón E): aquí están tus objetos
func alternar_mochila():
	if mochila_capa != null:
		cerrar_mochila()
		return
	if accesorio_activo != "mochila" or not partida_en_curso or jugador == null or mp.get("activo", false):
		return
	if get_tree().paused or pausa_capa != null:
		return
	get_tree().paused = true
	mochila_capa = CanvasLayer.new()
	mochila_capa.layer = 106
	mochila_capa.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(mochila_capa)
	var fondo = ColorRect.new()
	fondo.color = Color(0, 0, 0, 0.78)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	mochila_capa.add_child(fondo)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centro = CenterContainer.new()
	mochila_capa.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var caja = VBoxContainer.new()
	caja.add_theme_constant_override("separation", 16)
	caja.custom_minimum_size = Vector2(640, 0)
	centro.add_child(caja)
	nube_etiqueta(caja, t("mochila_title"), 48, Color(0.85, 0.55, 0.25))
	if not mochila_linterna and sandwiches <= 0:
		nube_etiqueta(caja, t("mochila_vacia"), 26, Color(0.6, 0.6, 0.6))
	if mochila_linterna:
		mochila_fila(caja, Vector2(20, 28), t("mochila_linterna_n"), t("mochila_linterna_d"), false)
	if sandwiches > 0:
		# El sándwich usa la textura de la linterna al doble de tamaño
		mochila_fila(caja, Vector2(40, 56), t("sandwich_n") + " x" + str(sandwiches), t("sandwich_d"), true)
	var cerrar = crear_boton_en(caja, t("mochila_cerrar"), 240, 60, 30)
	cerrar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cerrar.pressed.connect(cerrar_mochila)
	cerrar.grab_focus.call_deferred()


func mochila_fila(caja: VBoxContainer, tam_icono: Vector2, nombre: String, desc: String, comible: bool):
	var fila = HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 20)
	caja.add_child(fila)
	var marco = Control.new()
	marco.custom_minimum_size = Vector2(70, 70)
	fila.add_child(marco)
	var icono = ColorRect.new()  # la textura de la linterna
	icono.size = tam_icono
	icono.position = Vector2(35, 35) - tam_icono / 2.0
	icono.color = Color(1, 0.95, 0.4)
	marco.add_child(icono)
	var textos = VBoxContainer.new()
	textos.custom_minimum_size = Vector2(340, 0)
	fila.add_child(textos)
	var n = Label.new()
	n.text = nombre
	n.add_theme_font_size_override("font_size", 28)
	textos.add_child(n)
	var d = Label.new()
	d.text = desc
	d.add_theme_font_size_override("font_size", 16)
	d.modulate = Color(0.7, 0.7, 0.7)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	textos.add_child(d)
	if comible:
		var comer = crear_boton_en(fila, t("sandwich_comer"), 150, 54, 24)
		comer.pressed.connect(_comer_desde_mochila)


func _comer_desde_mochila():
	cerrar_mochila()
	usar_sandwich()


func cerrar_mochila():
	if mochila_capa != null:
		mochila_capa.queue_free()
		mochila_capa = null
		get_tree().paused = false


func usar_sandwich():
	if accesorio_activo != "mochila" or sandwiches <= 0 or jugador == null or reiniciando or mp.get("pvp", false):
		return
	sandwiches -= 1
	if nivel_actual >= nivel_corazones and corazones < corazones_max:
		corazones += 1
		actualizar_corazones()
	tiempo_invulnerable = 4.0
	texto_invencible.visible = true
	actualizar_sandwich_hud()
	mostrar_mensaje(t("sandwich_used"), Color(1, 0.8, 0.4), 330)


func _on_puerta_k_tocada(body):
	if body != jugador or puerta_k_entrando:
		return
	puerta_k_entrando = true
	puerta_k_activa = false
	kkk_desbloqueado = true
	guardar_logros()
	Engine.set_meta("kkk_secreto", true)  # sobrevive al reinicio de la escena: el menú muestra la pantalla secreta
	_volver_al_menu.call_deferred()


func terminar_generacion():
	# Se actualiza una vez por nivel, no en cada frame de física.
	rojos_cache = get_tree().get_nodes_in_group("rojos")
	if mp.get("en_carrera", false):
		bot_carrera_cachear_mapa.call_deferred(nivel_actual, mp_intento)
		randomize()
	# Reposicionamos al jugador
	if jugador:
		jugador.position = Vector2(96, 5 * tamaño_bloque + 32)
		if spawn_libre != Vector2.ZERO:
			jugador.position = spawn_libre
	else:
		crear_jugador_auxiliar()
	actualizar_pico()

	actualizar_luz()
	actualizar_velocidad()
	if debug_activo:
		aplicar_debug()  # las paredes del nivel nuevo también se atraviesan

	# Pistola solo en los niveles 36 a 40 (los únicos con algo que disparar) y dash desde el 38
	tiene_arma = nivel_actual >= nivel_armas and nivel_actual <= nivel_jefe
	tiene_dash = nivel_actual >= nivel_dash
	actualizar_arma_visual()
	actualizar_botones_accion()
	preparar_puerta_k()
	preparar_puerta_roja()
	actualizar_aspecto_k()
	actualizar_mochila_visual()
	actualizar_sandwich_hud()
	var es_tel = dispositivo_actual == "telefono"
	if nivel_actual == nivel_armas:
		mostrar_mensaje.call_deferred(t("gun_msg") % ("F" if es_tel else t("click")), Color(1, 0.84, 0), 330)
	elif nivel_actual == nivel_dash:
		mostrar_mensaje.call_deferred(t("dash_msg") % ("D" if es_tel else "SHIFT"), Color(0.5, 0.9, 1), 330)


# ==========================================
# NIVELES 26 A 35 Y NUEVOS 41 A 45: SLIME, BLOQUES FANTASMA, FUEGO Y TUTORIAL
# ==========================================
# Cada nivel es una fila de "salas" separadas por muros con un bloque fantasma.
# El bloque fantasma solo se puede cruzar mientras sales disparado por un slime.
# Cada sala tiene su slime pegado al muro de la izquierda, en la misma fila que el
# bloque fantasma de su muro: empuja contra el slime y salta hacia él.
# La fuerza del disparo depende de los segundos que cargues (1, 2 o 3).
# NIVELES 41 A 45: además, cada slime sirve UNA sola vez (si fallas hay que romper el muro, ver procesar_romper)
# y el nivel es oscuro: la linterna está cerca del inicio.
func generar_nivel_slime():
	# Tamaño de cada sala (celdas libres entre el slime y el muro).
	# Se mezclan en orden aleatorio en cada intento, pero siempre hay camino de un slime al siguiente.
	# Sala de 1 a 5 = basta 1 s de carga, de 7 a 9 = hacen falta 2 s, de 10 a 12 = hacen falta 3 s.
	# (el último muro nunca puede pasar de la columna 16: suma + 2 * salas - 1 <= 16)
	var planos_gaps = {
		26: [9],
		27: [6, 4],
		28: [4, 2, 2],
		29: [3, 2, 1, 1],
		30: [2, 1, 1, 1, 1],
		31: [7, 4],
		32: [12, 1],
		33: [4, 7],
		34: [9, 3],
		35: [11, 2],
		# Niveles nuevos (slimes de 1 uso + oscuridad + fuego)
		41: [8, 3],
		42: [6, 3, 2],
		43: [10, 3],
		44: [4, 2, 2, 1],
		45: [8, 1, 2],
	}
	var gaps = planos_gaps.get(nivel_actual, [2, 1, 1, 1, 1]).duplicate()
	if nivel_actual != nivel_slime:
		gaps.shuffle()  # el nivel 26 es el tutorial y siempre es igual

	# Columna de cada muro según los tamaños de sala
	var puertas = []
	var inicio_sala = 0
	for g in gaps:
		var w = inicio_sala + g + 1
		puertas.append(w)
		inicio_sala = w + 1
	var n = puertas.size()
	puertas_nivel = puertas.duplicate()  # para saber qué muros se pueden romper (niveles 41 a 45)

	# Fila por la que se cruza cada muro (distinta a la del muro anterior)
	var filas_paso = []
	for k in range(n):
		var f = randi_range(1, filas - 2)
		if nivel_actual == nivel_slime:
			f = 5  # el tutorial es recto
		while k > 0 and f == filas_paso[k - 1]:
			f = randi_range(1, filas - 2)
		filas_paso.append(f)

	# Muros con su bloque fantasma
	for k in range(n):
		for y in range(filas):
			if y == filas_paso[k]:
				crear_bloque_pasa(puertas[k], y)
			else:
				colocar_pared(puertas[k], y)

	# Slimes: el primero al borde izquierdo y los demás pegados al muro anterior
	for k in range(n):
		var col_slime = 0 if k == 0 else puertas[k - 1] + 1
		crear_slime(col_slime, filas_paso[k])

	# Bloques de fuego (niveles 31 en adelante): ocupan la fila del disparo antes del bloque fantasma.
	# Si te impulsas poco caes en el fuego; si te impulsas mucho pasas volando por encima.
	if nivel_actual >= nivel_fuego:
		for k in range(n):
			var col_slime_f = 0 if k == 0 else puertas[k - 1] + 1
			for x in range(col_slime_f + 3, puertas[k]):
				colocar_bloque_rojo(x, filas_paso[k])

	# Bloques rojos sueltos en las salas (desde el nivel 28). Nunca tapan la fila de aterrizaje,
	# la fila del disparo ni la columna junto al slime, así que siempre hay camino.
	var rojos_total = 0
	if nivel_actual >= 28:
		rojos_total = mini((nivel_actual - 27) * 2, 12)
	var celdas_rojas = []
	for k in range(n):
		var lo = 0 if k == 0 else puertas[k - 1] + 1
		var hi = puertas[k] - 1
		for x in range(lo + 2, hi + 1):
			for y in range(filas):
				if y == filas_paso[k] or (k > 0 and y == filas_paso[k - 1]):
					continue
				if k == 0 and (y == 5 or x < 3):
					continue
				celdas_rojas.append(Vector2i(x, y))
	celdas_rojas.shuffle()
	var ocupadas = {}
	for i in range(min(rojos_total, celdas_rojas.size())):
		colocar_bloque_rojo(celdas_rojas[i].x, celdas_rojas[i].y)
		ocupadas[celdas_rojas[i]] = true

	# Niveles 41 a 45: terreno variado dentro de las salas (bloques de mapa sueltos arriba, abajo
	# y en medio). Se rompen sin gastar el slime. Nunca tapan la fila de disparo, la de aterrizaje,
	# la columna del slime ni la zona de la linterna, y como mucho 3 seguidos por columna: siempre hay camino.
	if nivel_actual >= nivel_slime2:
		for k in range(n):
			var lo2 = 0 if k == 0 else puertas[k - 1] + 1
			var hi2 = puertas[k] - 1
			for x in range(lo2 + 2, hi2 + 1):
				if randf() > 0.85:
					continue
				var largo = randi_range(1, 3)
				var y0 = randi_range(0, filas - largo)
				if randf() < 0.4:
					y0 = 0 if randf() < 0.5 else filas - largo  # pegado al techo o al suelo
				for dy in range(largo):
					var y = y0 + dy
					if y == filas_paso[k] or (k > 0 and y == filas_paso[k - 1]) or ocupadas.has(Vector2i(x, y)):
						continue  # esas celdas se dejan libres para que siempre haya camino
					if k == 0 and (y == 5 or x < 3 or y == 3):
						continue
					var bloque = colocar_pared(x, y)
					bloque.set_meta("terreno", true)
					bloque.modulate = Color(0.8, 0.8, 0.9)
					ocupadas[Vector2i(x, y)] = true

	# Mini tutorial del nivel 26: texto y flechas parpadeantes
	if nivel_actual == nivel_slime:
		texto_tutorial.text = t("tut_slime")
		texto_tutorial.visible = true
		# Flechas hacia atrás, hacia el slime
		for x in [215, 150, 85]:
			crear_flecha_tutorial(Vector2(x, 4 * tamaño_bloque + 32), false)
		# Flechas hacia adelante, hacia el bloque fantasma
		for x in [420, 490, 560]:
			crear_flecha_tutorial(Vector2(x, 4 * tamaño_bloque + 32), true)
	elif nivel_actual == nivel_fuego:
		texto_tutorial.text = t("tut_fire")
		texto_tutorial.visible = true
	elif nivel_actual == nivel_slime2:
		# Primer nivel nuevo: avisa que el slime es de 1 uso y cómo romper el muro si fallas
		texto_tutorial.position = Vector2(200, 85)
		texto_tutorial.modulate = Color(1, 1, 0.5)
		texto_tutorial.text = t("tut_new")
		texto_tutorial.visible = true

	# Niveles nuevos: la linterna está en la columna 1 (siempre antes del primer muro)
	if nivel_actual >= nivel_slime2:
		crear_linterna(Vector2i(1, 3))


# ==========================================
# NIVELES 41 A 45: SLIMES QUE DISPARAN HACIA LOS 4 LADOS
# ==========================================
# El mapa se corta en salas con muros rectos (verticales u horizontales). Cada sala tiene su slime
# pegado al lado contrario del muro y un bloque fantasma en el muro, en línea con el slime.
# Así hay disparos hacia la derecha, la izquierda, arriba y abajo. El inicio, la linterna y la
# puerta cambian de lugar en cada intento. Todo se comprueba con un buscador de caminos:
# siempre se puede llegar del aterrizaje al siguiente slime, y de la última sala a la puerta.
const DIRS4 = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


func _slf_camino(desde: Vector2i, hasta: Vector2i, bloq: Dictionary) -> bool:
	if bloq.has(desde) or bloq.has(hasta):
		return false
	var visto = {}
	visto[desde] = true
	var cola = [desde]
	while not cola.is_empty():
		var c: Vector2i = cola.pop_front()
		if c == hasta:
			return true
		for d in DIRS4:
			var nx: Vector2i = c + d
			if nx.x < 0 or nx.y < 0 or nx.x >= columnas or nx.y >= filas:
				continue
			if visto.has(nx) or bloq.has(nx):
				continue
			visto[nx] = true
			cola.append(nx)
	return false


func _slf_pares_ok(pares: Array, bloq: Dictionary) -> bool:
	for par in pares:
		if not _slf_camino(par[0], par[1], bloq):
			return false
	return true


# Busca un camino de n saltos entre regiones (cada salto = un slime + un bloque fantasma)
func _slf_ruta(aristas: Dictionary, actual: int, destino: int, restante: int, visitadas: Dictionary, ruta: Array) -> bool:
	if restante == 0:
		return actual == destino
	if actual == destino:
		return false
	var lista = aristas.get(actual, []).duplicate()
	lista.shuffle()
	for e in lista:
		if visitadas.has(e.b):
			continue
		visitadas[e.b] = true
		ruta.append(e)
		if _slf_ruta(aristas, e.b, destino, restante - 1, visitadas, ruta):
			return true
		ruta.pop_back()
		visitadas.erase(e.b)
	return false


# Parte el mapa en regiones con muros rectos (verticales y horizontales) y busca un camino de
# slimes desde el inicio (1, 5) hasta la puerta (última columna, fila 5). Cada salto del camino
# puede ir hacia cualquier lado: derecha, izquierda, arriba o abajo. Devuelve {} si no sirvió.
func _slf_plan(n: int) -> Dictionary:
	# 1) Cortes: cada muro cruza todo el rectángulo que parte, y deja lados de al menos 3 celdas
	var rects = [{"x0": 0, "x1": columnas - 1, "y0": 0, "y1": filas - 1}]
	var cortes = []
	var objetivo = n + randi_range(2, 4)
	var seguridad = 0
	while rects.size() < objetivo and seguridad < 80:
		seguridad += 1
		var posibles = []
		for i in range(rects.size()):
			var rr = rects[i]
			if rr.x1 - rr.x0 + 1 >= 7 or rr.y1 - rr.y0 + 1 >= 7:
				posibles.append(i)
		if posibles.is_empty():
			break
		var idx: int = posibles[randi() % posibles.size()]
		var r: Dictionary = rects[idx]
		var ancho = r.x1 - r.x0 + 1
		var alto = r.y1 - r.y0 + 1
		var vertical = ancho >= 7 and (alto < 7 or randf() < float(ancho) / float(ancho + alto))
		if vertical:
			var c = randi_range(r.x0 + 3, r.x1 - 3)
			rects[idx] = {"x0": r.x0, "x1": c - 1, "y0": r.y0, "y1": r.y1}
			rects.append({"x0": c + 1, "x1": r.x1, "y0": r.y0, "y1": r.y1})
			cortes.append({"vertical": true, "pos": c, "a": r.y0, "b": r.y1})
		else:
			var c = randi_range(r.y0 + 3, r.y1 - 3)
			rects[idx] = {"x0": r.x0, "x1": r.x1, "y0": r.y0, "y1": c - 1}
			rects.append({"x0": r.x0, "x1": r.x1, "y0": c + 1, "y1": r.y1})
			cortes.append({"vertical": false, "pos": c, "a": r.x0, "b": r.x1})

	# 2) Etiquetas: región de cada celda libre y corte de cada celda de muro
	var reg = {}
	for i in range(rects.size()):
		var rr = rects[i]
		for x in range(rr.x0, rr.x1 + 1):
			for y in range(rr.y0, rr.y1 + 1):
				reg[Vector2i(x, y)] = i
	var muro_de = {}
	for ci in range(cortes.size()):
		var co = cortes[ci]
		for t in range(co.a, co.b + 1):
			var cell = Vector2i(co.pos, t) if co.vertical else Vector2i(t, co.pos)
			muro_de[cell] = ci
			reg.erase(cell)
	var celda_ini = Vector2i(1, 5)
	var celda_fin = Vector2i(columnas - 1, 5)
	if not reg.has(celda_ini) or not reg.has(celda_fin):
		return {}
	var r_ini: int = reg[celda_ini]
	var r_fin: int = reg[celda_fin]
	if r_ini == r_fin:
		return {}

	# 3) Pasos posibles entre regiones vecinas: se cruza un muro por una celda con región a cada lado
	var aristas = {}
	for cell in muro_de:
		var co2 = cortes[muro_de[cell]]
		var pares_v = []
		if co2.vertical:
			pares_v = [[cell + Vector2i(-1, 0), cell + Vector2i(1, 0), Vector2i(1, 0)]]
		else:
			pares_v = [[cell + Vector2i(0, -1), cell + Vector2i(0, 1), Vector2i(0, 1)]]
		var p0 = pares_v[0]
		if not (reg.has(p0[0]) and reg.has(p0[1])):
			continue
		for sentido in [1, -1]:
			var desde: Vector2i = p0[0] if sentido == 1 else p0[1]
			var dir: Vector2i = p0[2] * sentido
			var a: int = reg[desde]
			var b: int = reg[desde + dir * 2]
			# celdas de la región A en línea recta detrás del muro
			var largo = 0
			var q = cell - dir
			while reg.get(q, -1) == a:
				largo += 1
				q -= dir
			if largo < 2:
				continue
			if not aristas.has(a):
				aristas[a] = []
			var encontrada = false
			for e in aristas[a]:
				if e.b == b and e.d == dir:
					e.celdas.append({"c": cell, "largo": largo})
					encontrada = true
			if not encontrada:
				aristas[a].append({"b": b, "d": dir, "celdas": [{"c": cell, "largo": largo}]})

	# 4) Camino de n saltos de la región del inicio a la de la puerta, con direcciones variadas
	var ruta = []
	var visitadas = {}
	visitadas[r_ini] = true
	if not _slf_ruta(aristas, r_ini, r_fin, n, visitadas, ruta):
		return {}
	var dirs_distintas = {}
	for e in ruta:
		dirs_distintas[e.d] = true
	if dirs_distintas.size() < mini(3, n):
		return {}

	# 5) Un slime y un fantasma por salto
	var salas = []
	var usadas = {}
	for k in range(ruta.size()):
		var e = ruta[k]
		var ch = e.celdas[randi() % e.celdas.size()]
		var d: Vector2i = e.d
		var horiz = d.x != 0
		var pool = [1, 2, 3, 4, 5, 7, 8, 10] if horiz else [1, 2, 3, 4, 5]
		var validos = []
		for gg in pool:
			if gg <= ch.largo - 1:
				validos.append(gg)
		if validos.is_empty():
			return {}
		var hueco: int = validos[randi() % validos.size()]
		var s: Vector2i = ch.c - d * (hueco + 1)
		if s == celda_ini or s == celda_fin or usadas.has(s):
			return {}
		usadas[s] = true
		var fuego = []
		if nivel_actual >= nivel_fuego:
			for i in range(3, hueco + 1):
				fuego.append(s + d * i)
		salas.append({"s": s, "d": d, "gh": ch.c, "hueco": hueco, "fuego": fuego,
			"entrada": ch.c + d, "id": k, "sp": int(muro_de[ch.c])})

	# Celdas sólidas (muros sin los fantasmas + slimes) para saber hasta dónde llega cada vuelo
	var fantasmas = {}
	for sa in salas:
		fantasmas[sa.gh] = true
	var paredes = []
	var solidas = {}
	for cell in muro_de:
		if not fantasmas.has(cell):
			paredes.append({"c": cell, "sp": int(muro_de[cell])})
			solidas[cell] = true
	for sa in salas:
		solidas[sa.s] = true
	var fuegos = {}
	for sa in salas:
		for c in sa.fuego:
			fuegos[c] = true
	var lineas = {}
	for sa in salas:
		var c: Vector2i = sa.entrada
		var linea = []
		while c.x >= 0 and c.y >= 0 and c.x < columnas and c.y < filas and not solidas.has(c):
			linea.append(c)
			lineas[c] = true
			c += sa.d
		sa["linea"] = linea
		if linea.is_empty():
			return {}
	for c in fuegos:
		if lineas.has(c) or solidas.has(c):
			return {}  # no puedes aterrizar sobre fuego

	# Celdas de las regiones por donde pasa el camino (ahí van los bloques sueltos)
	var en_ruta = {}
	var regiones_ruta = {}
	regiones_ruta[r_ini] = true
	for e in ruta:
		regiones_ruta[e.b] = true
	for cell in reg:
		if regiones_ruta.has(reg[cell]):
			en_ruta[cell] = true
	return {"salas": salas, "solidas": solidas, "fuegos": fuegos, "lineas": lineas,
		"paredes": paredes, "sala0": rects[r_ini], "ult": salas[salas.size() - 1], "en_ruta": en_ruta}


func generar_nivel_slime_libre():
	puertas_nivel = []
	var n = {27: 2, 28: 3, 29: 4, 30: 4, 31: 2, 32: 2, 33: 2, 34: 2, 35: 2, 41: 2, 42: 3, 43: 3, 44: 4, 45: 4}.get(nivel_actual, 3)
	for intento in range(400):
		var plan = _slf_plan(n)
		if plan.is_empty():
			continue
		if _slf_construir(plan):
			return
	generar_nivel_slime()  # (casi imposible) si nada sirvió, el generador clásico


func _slf_construir(plan: Dictionary) -> bool:
	var salas: Array = plan.salas
	var sala0: Dictionary = plan.sala0
	var s0: Vector2i = salas[0].s
	var stand0: Vector2i = s0 + salas[0].d

	# Celdas bloqueadas (muros, slimes, fuego) y celdas que nunca se decoran
	var bloq = {}
	for c in plan.solidas:
		bloq[c] = true
	for sa in salas:
		bloq[sa.gh] = true  # el fantasma es sólido si no vuelas
	for c in plan.fuegos:
		bloq[c] = true
	var reservadas = {}
	for c in plan.lineas:
		reservadas[c] = true
	for sa in salas:
		reservadas[sa.s + sa.d] = true
		reservadas[sa.entrada] = true
		reservadas[sa.s] = true
		var c: Vector2i = sa.s
		while c != sa.gh:
			reservadas[c] = true
			c += sa.d

	# Inicio y linterna dentro de la sala 0
	var cand = []
	for x in range(sala0.x0, sala0.x1 + 1):
		for y in range(sala0.y0, sala0.y1 + 1):
			var c = Vector2i(x, y)
			if not bloq.has(c) and not reservadas.has(c):
				cand.append(c)
	if cand.size() < 3:
		return false
	cand.shuffle()
	var spawn = Vector2i(1, 5)  # el inicio de siempre
	if bloq.has(spawn):
		return false
	var linterna: Vector2i = Vector2i(-1, -1)
	var oscuro = nivel_actual >= nivel_slime2  # solo los niveles 41 a 45 tienen linterna
	for c in cand:
		if oscuro and c != spawn and absi(c.x - spawn.x) + absi(c.y - spawn.y) >= 3:
			linterna = c
			break
	if linterna.x < 0 and oscuro:
		for c in cand:
			if c != spawn:
				linterna = c
				break
	reservadas[spawn] = true
	if oscuro:
		reservadas[linterna] = true

	# Puerta: siempre en su sitio de siempre (última columna, fila 5)
	var entrada_ult: Vector2i = plan.ult.entrada
	var celda_puerta = Vector2i(columnas - 1, 5)
	if bloq.has(celda_puerta):
		return false
	reservadas[celda_puerta] = true

	# Caminos que siempre deben existir
	var pares = [[spawn, stand0]]
	if oscuro:
		pares.append([spawn, linterna])
	for k in range(1, salas.size()):
		pares.append([salas[k - 1].entrada, salas[k].s + salas[k].d])
	pares.append([entrada_ult, celda_puerta])
	if not _slf_pares_ok(pares, bloq):
		return false

	# Fuego suelto y terreno variado (cada pieza se acepta solo si sigue habiendo camino)
	var libres = []
	for c in plan.en_ruta:
		if not bloq.has(c) and not reservadas.has(c):
			libres.append(c)
	libres.shuffle()
	var rojos = []
	var terreno = []
	var max_rojos = maxi(0, mini((nivel_actual - 27) * 2, 12))
	var max_terreno = randi_range(10, 18) if oscuro else 0
	for c in libres:
		if rojos.size() >= max_rojos:
			break
		bloq[c] = true
		if _slf_pares_ok(pares, bloq):
			rojos.append(c)
		else:
			bloq.erase(c)
	for c in libres:
		if terreno.size() >= max_terreno:
			break
		if bloq.has(c):
			continue
		bloq[c] = true
		if _slf_pares_ok(pares, bloq):
			terreno.append(c)
		else:
			bloq.erase(c)

	# Todo validado: ahora sí se crean los bloques
	for w in plan.paredes:
		var pared = colocar_pared(w.c.x, w.c.y)
		pared.set_meta("sid", int(w.sp))
	for sa in salas:
		crear_bloque_pasa(sa.gh.x, sa.gh.y)
		var slime = crear_slime(sa.s.x, sa.s.y)
		slime.set_meta("sid", int(sa.sp))
		for c in sa.fuego:
			colocar_bloque_rojo(c.x, c.y)
	for c in rojos:
		colocar_bloque_rojo(c.x, c.y)
	for c in terreno:
		var bloque = colocar_pared(c.x, c.y)
		bloque.set_meta("terreno", true)
		bloque.modulate = Color(0.8, 0.8, 0.9)

	if oscuro:
		crear_linterna(linterna)
	puerta.position = Vector2(celda_puerta.x * tamaño_bloque, celda_puerta.y * tamaño_bloque)
	spawn_libre = Vector2((spawn.x + 0.5) * tamaño_bloque, (spawn.y + 0.5) * tamaño_bloque)

	if nivel_actual == nivel_slime2:
		# Primer nivel nuevo: avisa que el slime es de 1 uso y cómo romper el muro si fallas
		texto_tutorial.position = Vector2(200, 85)
		texto_tutorial.modulate = Color(1, 1, 0.5)
		texto_tutorial.text = t("tut_new")
		texto_tutorial.visible = true
	return true


func agregar_modelo_slime(padre: Node, tam: Vector2, color_cuerpo: Color):
	# Modelo reutilizado para slimes normales, bloques del mod y proyectiles ILS.
	var cuerpo = ColorRect.new()
	cuerpo.size = tam
	cuerpo.color = color_cuerpo
	cuerpo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(cuerpo)

	var brillo = ColorRect.new()
	brillo.size = Vector2(maxf(4.0, tam.x - tam.x * 0.28), maxf(2.0, tam.y * 0.14))
	brillo.position = Vector2(tam.x * 0.14, tam.y * 0.12)
	brillo.color = Color(1, 1, 1, 0.3)
	brillo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(brillo)

	# Ojos escalados al tamaño del modelo para que también se reconozca en miniatura.
	for factor_x in [0.30, 0.64]:
		var ojo = ColorRect.new()
		ojo.size = Vector2(maxf(2.0, tam.x * 0.14), maxf(2.0, tam.y * 0.18))
		ojo.position = Vector2(tam.x * factor_x, tam.y * 0.48)
		ojo.color = Color(1, 1, 1)
		ojo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		padre.add_child(ojo)
		var pupila = ColorRect.new()
		pupila.size = Vector2(maxf(1.0, tam.x * 0.06), maxf(1.0, tam.y * 0.08))
		pupila.position = ojo.position + Vector2(ojo.size.x * 0.35, ojo.size.y * 0.35)
		pupila.color = Color(0, 0, 0)
		pupila.mouse_filter = Control.MOUSE_FILTER_IGNORE
		padre.add_child(pupila)


func color_slime() -> Color:
	# Cada texture pack tiene su color de slime para combinar
	match mod_activo:
		"ilp":
			return Color(0.45, 0.8, 1.0)   # celeste
		"ily":
			return Color(0.65, 0.85, 0.35)  # verde lima
		"ilg":
			return Color(0.2, 0.75, 0.75)   # turquesa
		"ils":
			return Color(0.12, 0.72, 0.18)    # verde slime brillante
		"ilb":
			return Color(0.7, 0.45, 1.0)    # violeta
		"kkk":
			return Color(0.02, 0.02, 0.02)  # negro (con detalles blancos)
	return Color(0.25, 0.85, 0.3)           # verde slime


func crear_slime(cx: int, cy: int) -> Node:
	var cuerpo = StaticBody2D.new()
	cuerpo.add_to_group("slimes")
	cuerpo.position = Vector2(cx * tamaño_bloque, cy * tamaño_bloque)

	var grafico = ColorRect.new()
	grafico.size = Vector2(tamaño_bloque, tamaño_bloque)
	grafico.color = color_slime()
	cuerpo.add_child(grafico)

	# Brillo y carita para que se vea como un slime
	var brillo = ColorRect.new()
	brillo.size = Vector2(tamaño_bloque - 12, 10)
	brillo.position = Vector2(6, 5)
	brillo.color = Color(1, 1, 1, 0.3)
	cuerpo.add_child(brillo)
	for ojo_x in [18, 40]:
		var ojo = ColorRect.new()
		ojo.size = Vector2(9, 11)
		ojo.position = Vector2(ojo_x, 24)
		ojo.color = Color(1, 1, 1)
		cuerpo.add_child(ojo)
		var pupila = ColorRect.new()
		pupila.size = Vector2(4, 5)
		pupila.position = Vector2(ojo_x + 3, 28)
		pupila.color = Color(0, 0, 0)
		cuerpo.add_child(pupila)

	var colision = CollisionShape2D.new()
	var forma = RectangleShape2D.new()
	forma.size = Vector2(tamaño_bloque, tamaño_bloque)
	colision.shape = forma
	colision.position = Vector2(tamaño_bloque / 2, tamaño_bloque / 2)
	cuerpo.add_child(colision)
	add_child(cuerpo)
	return cuerpo


# Bloque fantasma: sólido, pero solo se atraviesa mientras sales disparado por un slime
func crear_bloque_pasa(cx: int, cy: int):
	var cuerpo = StaticBody2D.new()
	cuerpo.add_to_group("pasas")
	cuerpo.position = Vector2(cx * tamaño_bloque, cy * tamaño_bloque)

	var c = color_slime()
	var grafico = ColorRect.new()
	grafico.size = Vector2(tamaño_bloque, tamaño_bloque)
	grafico.color = Color(c.r, c.g, c.b, 0.4)
	cuerpo.add_child(grafico)

	# Borde del color del slime
	var borde = ReferenceRect.new()
	borde.size = Vector2(tamaño_bloque, tamaño_bloque)
	borde.border_color = c
	borde.border_width = 3.0
	borde.editor_only = false
	cuerpo.add_child(borde)

	var colision = CollisionShape2D.new()
	var forma = RectangleShape2D.new()
	forma.size = Vector2(tamaño_bloque, tamaño_bloque)
	colision.shape = forma
	colision.position = Vector2(tamaño_bloque / 2, tamaño_bloque / 2)
	cuerpo.add_child(colision)
	add_child(cuerpo)


# Flecha parpadeante del tutorial
func crear_flecha_tutorial(pos: Vector2, hacia_derecha: bool):
	var flecha = Polygon2D.new()
	flecha.add_to_group("flechas")
	var puntos = PackedVector2Array([Vector2(-14, -12), Vector2(14, 0), Vector2(-14, 12)])
	if not hacia_derecha:
		puntos = PackedVector2Array([Vector2(14, -12), Vector2(-14, 0), Vector2(14, 12)])
	flecha.polygon = puntos
	flecha.position = pos
	flecha.color = Color(1, 1, 0.4)
	add_child(flecha)

	var tween = flecha.create_tween().set_loops()
	tween.tween_property(flecha, "modulate:a", 0.15, 0.45)
	tween.tween_property(flecha, "modulate:a", 1.0, 0.45)


# ==========================================
# NIVELES 36 A 40: PISTOLA, DASH Y EL SLIME GIGANTE
# ==========================================
# Colores según el texture pack: el fuego es el color de los bloques rojos del pack
func color_fuego() -> Color:
	match mod_activo:
		"ilp":
			return Color(0.6, 0.2, 0.85)
		"ily":
			return Color(1, 0.55, 0.05)
		"ilg":
			return Color(0.5, 0.8, 0.5)
		"ilb":
			return Color(0.2, 0.5, 0.75)
		"ils":
			return Color(0.9, 0.06, 0.08) # disparos rojos para ILS
		"kkk":
			return Color(1, 1, 1)  # los malos son blancos
	return Color(0.9, 0.05, 0.05)


# La pistola es negra en el juego base y toma un tono oscuro del color del pack
func color_arma() -> Color:
	var skin = obtener_skin(false)
	# Sin pack (juego base) la pistola es negra
	if typeof(skin) != TYPE_DICTIONARY or not skin.has("color"):
		return Color(0.04, 0.04, 0.04)
	var color_base: Color = skin
	return color_base.darkened(0.55)


# Dibuja la pistola (cañón + empuñadura) pegada al personaje
func crear_arma():
	arma_nodo = Node2D.new()
	arma_nodo.position = Vector2(0, 4)
	arma_nodo.visible = false
	jugador.add_child(arma_nodo)
	construir_arma()


# Cada texture pack tiene su propia pistola con otra forma y otros colores.
# La pistola apunta hacia la derecha; el nodo entero gira hacia donde apuntas.
func construir_arma():
	for parte in arma_nodo.get_children():
		arma_nodo.remove_child(parte)
		parte.queue_free()
	construir_arma_en(arma_nodo, mod_activo)

	# Accesorio Pistolas dobles: una segunda pistola igual, pegada a la primera
	arma_nodo.position = Vector2(0, 4)
	if accesorio_activo == "pistolas":
		arma_nodo.position = Vector2(0, 14)  # una pistola en cada lado del personaje (no una sobre otra)
		var segunda = Node2D.new()
		segunda.name = "Arma2"
		segunda.position = Vector2(0, -28)
		for parte in arma_nodo.get_children():
			segunda.add_child(parte.duplicate())
		arma_nodo.add_child(segunda)


# Dibuja la pistola de un texture pack dentro de `nodo` (la usan tu personaje y los fantasmas de los demás)
var arma_destino: Node2D
func construir_arma_en(nodo: Node2D, mod: String):
	arma_destino = nodo
	match mod:
		"ilp":
			# Pistola rosa: cañón corto y gordito, punta morada y carita :3
			parte_arma(12, -8, 24, 12, Color(1, 0.55, 0.75))
			parte_arma(36, -8, 7, 12, Color(0.6, 0.2, 0.85))
			parte_arma(15, 4, 10, 14, Color(0.6, 0.2, 0.85))
			parte_arma(20, 4, 4, 4, Color(1, 0.8, 0.9))
			var cara = Label.new()
			cara.text = ":3"
			cara.add_theme_font_size_override("font_size", 11)
			cara.add_theme_color_override("font_color", Color(0.3, 0.05, 0.2))
			cara.position = Vector2(15, -10)
			nodo.add_child(cara)
		"ily":
			# Pistola amarilla: cuerpo grueso con rayas y punta naranja
			parte_arma(12, -8, 28, 12, Color(0.93, 0.85, 0.5))
			parte_arma(18, -8, 4, 12, Color(1, 0.55, 0.05))
			parte_arma(26, -8, 4, 12, Color(1, 0.55, 0.05))
			parte_arma(40, -7, 5, 10, Color(1, 0.55, 0.05))
			parte_arma(14, 4, 11, 14, Color(1, 0.55, 0.05))
		"ilg":
			# Pistola verde: cañón largo y fino con mira y cargador claro
			parte_arma(12, -5, 32, 7, Color(0.1, 0.4, 0.15))
			parte_arma(44, -6, 5, 9, Color(0.5, 0.8, 0.5))
			parte_arma(38, -9, 4, 4, Color(0.5, 0.8, 0.5))
			parte_arma(13, 2, 8, 16, Color(0.1, 0.4, 0.15))
			parte_arma(22, 2, 6, 10, Color(0.5, 0.8, 0.5))
		"ilb":
			# Pistola azul futurista: cuerpo oscuro con franja celeste brillante
			parte_arma(12, -7, 30, 10, Color(0.02, 0.04, 0.18))
			parte_arma(16, -4, 22, 3, Color(0.2, 0.5, 0.75))
			parte_arma(42, -6, 6, 8, Color(0.2, 0.5, 0.75))
			parte_arma(14, 3, 9, 14, Color(0.02, 0.04, 0.18))
			parte_arma(14, 16, 9, 3, Color(0.2, 0.5, 0.75))
		"ils":
			# Pistola I LOVE SLIME: cuerpo verde, núcleo brillante, cañón lima y cargador orgánico.
			parte_arma(12, -8, 30, 12, Color(0.12, 0.48, 0.12))
			parte_arma(17, -5, 19, 4, Color(0.2, 1.0, 0.15))
			parte_arma(40, -7, 8, 10, Color(0.55, 1.0, 0.1))
			parte_arma(15, 4, 10, 14, Color(0.12, 0.48, 0.12))
			parte_arma(17, 7, 6, 5, Color(0.55, 1.0, 0.1))
		_:
			# Pistola básica negra
			parte_arma(14, -6, 24, 9, Color(0.04, 0.04, 0.04))
			parte_arma(15, 2, 9, 15, Color(0.04, 0.04, 0.04))
			parte_arma(36, -8, 3, 3, Color(0.3, 0.3, 0.3))


# Una pieza rectangular de la pistola
func parte_arma(x: float, y: float, ancho: float, alto: float, color: Color):
	var pieza = ColorRect.new()
	pieza.position = Vector2(x, y)
	pieza.size = Vector2(ancho, alto)
	pieza.color = color
	pieza.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arma_destino.add_child(pieza)


func actualizar_arma_visual():
	if arma_nodo == null:
		return
	arma_nodo.visible = tiene_arma
	construir_arma()  # por si cambiaste de texture pack desde el menú


# Botones D (dash) y F (disparo) para teléfonos, y Z (consola) solo para el dueño
func crear_botones_accion():
	# F en la esquina de abajo a la izquierda y D justo a su lado
	boton_fuego = crear_boton_accion("F", Vector2(55, 585), _fuego_pulsado, _fuego_soltado)
	boton_dash = crear_boton_accion("D", Vector2(145, 585), intentar_dash, _sin_accion)
	# Z arriba a la izquierda (junto al nivel): abre la consola en el APK / teléfono
	boton_z = crear_boton_accion("Z", Vector2(250, 50), abrir_consola, _sin_accion)
	# S: comer sándwich (solo con la mochila y si tienes alguno)
	boton_sandwich = crear_boton_accion("E", Vector2(235, 585), alternar_mochila, _sin_accion)
	boton_sandwich.visible = false


func _fuego_pulsado():
	fuego_tactil = true


func _fuego_soltado():
	fuego_tactil = false


func _sin_accion():
	pass


func crear_boton_accion(texto: String, pos: Vector2, al_pulsar: Callable, al_soltar: Callable) -> TouchScreenButton:
	var lado = 70
	var boton = TouchScreenButton.new()
	boton.position = pos
	boton.visible = false
	var forma = RectangleShape2D.new()
	forma.size = Vector2(lado, lado)
	boton.shape = forma

	var fondo = ColorRect.new()
	fondo.size = Vector2(lado, lado)
	fondo.position = Vector2(-lado / 2, -lado / 2)
	fondo.color = Color(0, 0, 0, 0.9)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boton.add_child(fondo)

	var etiqueta = Label.new()
	etiqueta.text = texto
	etiqueta.add_theme_font_size_override("font_size", 40)
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiqueta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	etiqueta.size = Vector2(lado, lado)
	etiqueta.position = Vector2(-lado / 2, -lado / 2)
	etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boton.add_child(etiqueta)

	boton.pressed.connect(func():
		fondo.color = Color(0.3, 0.3, 0.3, 0.95)
		al_pulsar.call()
	)
	boton.released.connect(func():
		fondo.color = Color(0, 0, 0, 0.9)
		al_soltar.call()
	)
	capa_interfaz.add_child(boton)
	return boton


func actualizar_botones_accion():
	var es_tel = dispositivo_actual == "telefono"
	if boton_fuego:
		boton_fuego.visible = es_tel and tiene_arma
	if boton_dash:
		boton_dash.visible = es_tel and tiene_dash
	if not tiene_arma:
		fuego_tactil = false
	actualizar_boton_z()


# La consola es solo del dueño: hay que tener el nombre de usuario KANSITOXSZ
# (se consigue escribiendo el código secreto en el menú). Vale en PC y en teléfono.
func tiene_consola() -> bool:
	return nombre_usuario == NOMBRE_DUENO


# El botón Z solo aparece en teléfono y únicamente para el dueño.
# En PC la consola se abre con la tecla Z (también solo para el dueño).
func actualizar_boton_z():
	if boton_z == null:
		return
	var en_telefono = OS.has_feature("android") or dispositivo_actual == "telefono"
	boton_z.visible = en_telefono and tiene_consola()


# Dirección que se está pulsando (las flechas opuestas se cancelan)
func direccion_pulsada() -> Vector2:
	var d = Vector2.ZERO
	if Input.is_action_pressed("ui_right"):
		d.x += 1
	if Input.is_action_pressed("ui_left"):
		d.x -= 1
	if Input.is_action_pressed("ui_down"):
		d.y += 1
	if Input.is_action_pressed("ui_up"):
		d.y -= 1
	return d


func reiniciar_armas():
	for grupo in ["balas", "fuego_boss", "boss", "enemigos", "balas_tutorial"]:
		for nodo in get_tree().get_nodes_in_group(grupo):
			nodo.queue_free()
	jefe = null
	jefe_vivo = false
	dash_activo = 0.0
	dash_cd = 0.0
	fuego_cd = 0.0
	if jefe_barra:
		jefe_barra_fondo.visible = false
		jefe_barra.visible = false
		jefe_nombre.visible = false
	if sprite_jugador:
		sprite_jugador.scale = escala_personaje()


func procesar_armas(delta):
	if jugador == null:
		return
	fuego_cd -= delta
	dash_cd -= delta

	# Dash: mientras dura dejas una estela y no recibes daño
	if dash_activo > 0.0:
		dash_activo -= delta
		crear_estela()

	# Hacia dónde mira el personaje (la pistola gira con él).
	# En un computador apuntas con el mouse; en teléfono mira hacia donde caminas.
	var es_pc_real = OS.has_feature("pc")
	var d = direccion_pulsada()
	if es_pc_real and tiene_arma:
		var haz = get_global_mouse_position() - jugador.position
		if haz.length() > 4.0:
			mirando = haz.normalized()
	elif d != Vector2.ZERO:
		mirando = d.normalized()

	# AIMBOT (solo opción TELÉFONO): apunta solo a la bala enemiga más cercana o, si no hay, a un slime en rango
	var dir_aimbot = Vector2.ZERO
	if aimbot_activo():
		dir_aimbot = buscar_objetivo_aimbot()
		if dir_aimbot != Vector2.ZERO:
			mirando = dir_aimbot

	if arma_nodo:
		arma_nodo.rotation = mirando.angle()
		arma_nodo.scale.y = -1.0 if mirando.x < 0 else 1.0

	# Disparo: click izquierdo en PC, botón F en teléfono (o solo, si el aimbot ve un objetivo)
	var click = es_pc_real and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var disparo_auto = aimbot_automatico and dir_aimbot != Vector2.ZERO
	if tiene_arma and not reiniciando and (click or fuego_tactil or disparo_auto):
		disparar(dir_aimbot)

	# Nivel 39: tutorial vacío para aprender a esquivar con dash
	if nivel_actual == 39:
		procesar_tutorial_dash(delta)
	elif nivel_actual < nivel_jefe:
		procesar_enemigos(delta)

	if nivel_actual == nivel_jefe:
		procesar_jefe(delta)


# ---------- Slimes pequeños (niveles 36 a 39) ----------
func crear_enemigos_slime(camino_orden: Array):
	var cantidad = nivel_actual - nivel_armas + 2  # 36 -> 2 ... 39 -> 5
	var indices = range(6, camino_orden.size() - 4)
	indices.shuffle()
	var usados = []
	for i in indices:
		if usados.size() >= cantidad:
			break
		var lejos = true
		for u in usados:
			if absi(u - i) < 4:
				lejos = false
		if lejos:
			usados.append(i)
			crear_enemigo_slime(camino_orden[i])


func crear_enemigo_slime(celda: Vector2i):
	var enemigo = Area2D.new()
	enemigo.add_to_group("enemigos")
	enemigo.position = Vector2((celda.x + 0.5) * tamaño_bloque, (celda.y + 0.5) * tamaño_bloque)
	enemigo.set_meta("vida", 3)
	enemigo.set_meta("cd", randf_range(1.0, 3.0))  # cada uno empieza a distinto tiempo

	var cuerpo = ColorRect.new()
	cuerpo.size = Vector2(44, 44)
	cuerpo.position = Vector2(-22, -22)
	cuerpo.color = Color(0.9, 0.05, 0.05)  # Los slimes enemigos siempre son rojos en todos los mods y en el juego base.
	enemigo.add_child(cuerpo)
	var brillo = ColorRect.new()
	brillo.size = Vector2(34, 6)
	brillo.position = Vector2(-17, -18)
	brillo.color = Color(1, 1, 1, 0.3)
	enemigo.add_child(brillo)
	for ojo_x in [-13, 4]:
		var ojo = ColorRect.new()
		ojo.size = Vector2(9, 11)
		ojo.position = Vector2(ojo_x, -8)
		ojo.color = Color(1, 1, 1)
		enemigo.add_child(ojo)
		var pupila = ColorRect.new()
		pupila.size = Vector2(4, 5)
		pupila.position = Vector2(ojo_x + 1, -4)
		pupila.color = Color(0, 0, 0)
		enemigo.add_child(pupila)

	var colision = CollisionShape2D.new()
	var forma = RectangleShape2D.new()
	forma.size = Vector2(44, 44)
	colision.shape = forma
	enemigo.add_child(colision)
	add_child(enemigo)


# Cada slime pequeño tira 1 bloque de fuego hacia ti cada 3 segundos
func procesar_enemigos(delta):
	if jugador == null or reiniciando:
		return
	for enemigo in get_tree().get_nodes_in_group("enemigos"):
		if enemigo.is_queued_for_deletion():
			continue
		var espera = float(enemigo.get_meta("cd")) - delta
		if espera <= 0.0:
			espera = 3.0
			var dir = (jugador.position - enemigo.position).normalized()
			var fuego = crear_proyectil(enemigo.position, dir * 260.0, 24, color_fuego(), "fuego_boss")
			fuego.body_entered.connect(_on_fuego_jefe_cuerpo.bind(fuego))
		enemigo.set_meta("cd", espera)


func danar_enemigo(enemigo: Node):
	var vida = int(enemigo.get_meta("vida")) - 1
	enemigo.set_meta("vida", vida)
	if vida <= 0:
		enemigo.remove_from_group("enemigos")
		enemigo.queue_free()
	else:
		enemigo.modulate = Color(1.6, 0.8, 0.8)
		var tween = enemigo.create_tween()
		tween.tween_property(enemigo, "modulate", Color(1, 1, 1), 0.12)


# Script sencillo para los proyectiles: avanzan en línea recta y se borran al salir de la pantalla
func obtener_script_proyectil() -> GDScript:
	if script_proyectil == null:
		script_proyectil = GDScript.new()
		script_proyectil.source_code = """
extends Area2D

var vel = Vector2.ZERO

func _physics_process(delta):
	position += vel * delta
	if position.x < -60 or position.x > 1220 or position.y < -60 or position.y > 700:
		queue_free()
"""
		script_proyectil.reload()
	return script_proyectil


func crear_proyectil(pos: Vector2, vel: Vector2, lado: int, color: Color, grupo: String) -> Area2D:
	var area = Area2D.new()
	area.set_script(obtener_script_proyectil())
	area.add_to_group(grupo)
	area.position = pos
	area.set("vel", vel)

	if mod_activo == "ils":
		# Los disparos usan el modelo de slime ya existente, en rojo; no un cuadrado ni otra textura.
		var grafico_slime = Node2D.new()
		grafico_slime.position = Vector2(-lado / 2, -lado / 2)
		area.add_child(grafico_slime)
		agregar_modelo_slime(grafico_slime, Vector2(maxf(lado, 22.0), maxf(lado, 22.0)), Color(0.9, 0.05, 0.05))
	else:
		var grafico = ColorRect.new()
		grafico.size = Vector2(lado, lado)
		grafico.position = Vector2(-lado / 2, -lado / 2)
		grafico.color = color
		area.add_child(grafico)

	var colision = CollisionShape2D.new()
	var forma = RectangleShape2D.new()
	forma.size = Vector2(lado, lado)
	colision.shape = forma
	area.add_child(colision)
	add_child(area)
	return area


# Disparo del jugador: una bolita de fuego del color del pack
func disparar(dir_forzada = Vector2.ZERO):
	if fuego_cd > 0.0:
		return
	fuego_cd = 0.25
	var dir = dir_forzada if dir_forzada != Vector2.ZERO else mirando
	var desvios = [Vector2.ZERO]
	if accesorio_activo == "pistolas":
		var lado = dir.rotated(PI / 2.0) * 14.0
		desvios = [lado, -lado]  # dos pistolas: dos balas paralelas
	for desvio in desvios:
		var bala = crear_proyectil(jugador.position + dir * 36 + desvio, dir * 700.0, 14, color_fuego().lightened(0.3), "balas")
		bala.body_entered.connect(_on_bala_cuerpo.bind(bala))
		bala.area_entered.connect(_on_bala_area.bind(bala))


func _on_bala_cuerpo(body, bala):
	if body == jugador or not is_instance_valid(bala):
		return
	if body is StaticBody2D:
		bala.queue_free()  # choca con una pared


func _on_bala_area(area, bala):
	if not is_instance_valid(bala) or bala.is_queued_for_deletion():
		return
	if area.is_in_group("boss"):
		danar_jefe(1)
		bala.queue_free()
	elif area.is_in_group("enemigos"):
		danar_enemigo(area)
		bala.queue_free()
	elif area.is_in_group("fuego_boss"):
		area.queue_free()  # tu disparo apaga el fuego del jefe
		bala.queue_free()
	elif area.is_in_group("rojos"):
		# En los niveles nuevos (41 a 45) el fuego del camino NO se destruye con disparos
		if nivel_actual < nivel_slime2:
			area.queue_free()  # los bloques rojos se destruyen con disparos
		bala.queue_free()


# ---------- AIMBOT (solo teléfono) ----------
# Niveles con slimes que disparan: 36 a 38 (slimes pequeños) y 40 (jefe). El 39 es el tutorial del dash.
func aimbot_activo() -> bool:
	if dispositivo_actual != "telefono" or not tiene_arma or jugador == null or reiniciando:
		return false
	return nivel_actual >= nivel_armas and nivel_actual != 39


# Devuelve la dirección del disparo: 1.º la bala enemiga más cercana (una por una),
# 2.º si no hay balas, el slime más cercano en rango. Nunca apunta a través de bloques blancos.
func buscar_objetivo_aimbot() -> Vector2:
	var arbol = get_tree()
	if arbol.get_nodes_in_group("fuego_boss").is_empty() and arbol.get_nodes_in_group("enemigos").is_empty() and arbol.get_nodes_in_group("boss").is_empty():
		return Vector2.ZERO
	# Celdas ocupadas por bloques blancos (y sus variantes en los mods)
	var paredes = {}
	for pared in get_tree().get_nodes_in_group("paredes"):
		paredes[Vector2i(floori(pared.position.x / tamaño_bloque), floori(pared.position.y / tamaño_bloque))] = true

	var origen = jugador.position
	var mejor_dir = Vector2.ZERO

	# 1) Bala enemiga más cercana
	var mejor_dist = rango_aimbot
	for fuego in get_tree().get_nodes_in_group("fuego_boss"):
		if fuego.is_queued_for_deletion():
			continue
		var dist = origen.distance_to(fuego.position)
		if dist >= mejor_dist:
			continue
		var futuro = punto_con_adelanto(origen, fuego.position, fuego.get("vel"))
		if not linea_libre(origen, futuro, paredes):
			continue
		mejor_dist = dist
		mejor_dir = (futuro - origen).normalized()
	if mejor_dir != Vector2.ZERO:
		return mejor_dir

	# 2) Sin balas: slime más cercano en rango (slimes pequeños o jefe)
	mejor_dist = rango_aimbot
	var objetivos = get_tree().get_nodes_in_group("enemigos") + get_tree().get_nodes_in_group("boss")
	for slime in objetivos:
		if slime.is_queued_for_deletion():
			continue
		var es_jefe = slime.is_in_group("boss")
		var dist = origen.distance_to(slime.position) - (100.0 if es_jefe else 0.0)
		if dist >= mejor_dist:
			continue
		var vel = Vector2(0, 148.5 * cos(0.9 * jefe_tiempo)) if es_jefe else Vector2.ZERO
		var futuro = punto_con_adelanto(origen, slime.position, vel)
		if not linea_libre(origen, futuro, paredes):
			continue
		mejor_dist = dist
		mejor_dir = (futuro - origen).normalized()
	return mejor_dir


# Punto donde estará el objetivo cuando llegue tu bala (700 px/s)
func punto_con_adelanto(origen: Vector2, pos: Vector2, vel: Vector2) -> Vector2:
	var futuro = pos
	for i in range(2):
		futuro = pos + vel * (origen.distance_to(futuro) / 700.0)
	return futuro


# true si no hay ningún bloque blanco entre los dos puntos
func linea_libre(desde: Vector2, hasta: Vector2, paredes: Dictionary) -> bool:
	var pasos = int(desde.distance_to(hasta) / 12.0)
	for i in range(1, pasos + 1):
		var p = desde.lerp(hasta, float(i) / pasos)
		if paredes.has(Vector2i(floori(p.x / tamaño_bloque), floori(p.y / tamaño_bloque))):
			return false
	return true


# ---------- Dash ----------
func intentar_dash():
	if not tiene_dash or dash_cd > 0.0 or impulsando or jugador == null or reiniciando or get_tree().paused:
		return
	var d = direccion_pulsada()
	if d == Vector2.ZERO:
		d = mirando
	d = d.normalized()
	dash_cd = 0.8
	dash_activo = 0.25
	jugador.set("impulso", d * 1000.0)
	jugador.set("tiempo_impulso", 0.14)

	# Pequeña animación: el personaje se estira en la dirección del dash y vuelve a la normalidad
	if sprite_jugador:
		var base = escala_personaje()
		if absf(d.x) >= absf(d.y):
			sprite_jugador.scale = base * Vector2(1.5, 0.7)
		else:
			sprite_jugador.scale = base * Vector2(0.7, 1.5)
		var tween = sprite_jugador.create_tween()
		tween.tween_property(sprite_jugador, "scale", base, 0.22)


# Cuadro azul que se desvanece detrás del personaje mientras hace dash
func crear_estela():
	var estela = ColorRect.new()
	estela.size = Vector2(50, 50)
	estela.position = jugador.position - Vector2(25, 25)
	estela.color = Color(0.6, 0.85, 1, 0.55)
	estela.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(estela)
	var tween = estela.create_tween()
	tween.tween_property(estela, "modulate:a", 0.0, 0.25)
	tween.tween_callback(estela.queue_free)


# ---------- Slime gigante (nivel 40) ----------
func generar_nivel_dash():
	# Campo vacío: solo el jugador, las balas y la puerta bloqueada por el tutorial.
	tutorial_dash_tiempo = 0.0
	tutorial_dash_esquivadas = 0
	puerta.position = Vector2((columnas - 1) * tamaño_bloque, 5 * tamaño_bloque)

	# Si ya completaste el tutorial una vez, no se repite nunca más:
	# la puerta está abierta desde el principio (por ejemplo, al volver desde el nivel 40).
	if tutorial_dash_completo:
		tutorial_dash_activo = false
		tutorial_dash_esquivadas = tutorial_dash_total
		puerta.visible = true
		texto_tutorial.visible = false
		return

	tutorial_dash_activo = true
	puerta.visible = false
	texto_tutorial.visible = true
	texto_tutorial.position = Vector2(230, 80)
	actualizar_texto_tutorial_dash()


# ÚNICO contador del tutorial: este texto es el que se actualiza al esquivar
func actualizar_texto_tutorial_dash():
	texto_tutorial.text = t("dash_counter") % [tutorial_dash_esquivadas, tutorial_dash_total]


func procesar_tutorial_dash(delta):
	if not tutorial_dash_activo or jugador == null or reiniciando:
		return
	tutorial_dash_tiempo += delta
	if tutorial_dash_tiempo >= tutorial_dash_intervalo:
		tutorial_dash_tiempo = 0.0
		var origen = Vector2(columnas * tamaño_bloque + 20, randf_range(100, 540))
		# La bala sale hacia donde estás tú en el momento del disparo
		var direccion = (jugador.position - origen).normalized()
		var bala = crear_proyectil(origen, direccion * 320.0, 28, color_slime(), "balas_tutorial")
		bala.body_entered.connect(_on_bala_tutorial_cuerpo.bind(bala))


func _on_bala_tutorial_cuerpo(body, bala):
	if body != jugador or not is_instance_valid(bala) or bala.is_queued_for_deletion():
		return
	# Si el tutorial ya terminó, las balas que quedaban en el aire no hacen nada
	if not tutorial_dash_activo:
		bala.queue_free()
		return
	if dash_activo > 0.0:
		tutorial_dash_esquivadas += 1
		actualizar_texto_tutorial_dash()
		# El contador parpadea en celeste para avisar que esquivaste (sin otro cartel ni otro número)
		texto_tutorial.modulate = Color(0.5, 0.95, 1)
		var tween = texto_tutorial.create_tween()
		tween.tween_property(texto_tutorial, "modulate", Color(1, 1, 0.5), 0.4)
		if tutorial_dash_esquivadas >= tutorial_dash_total:
			completar_tutorial_dash()
	else:
		mostrar_mensaje(t("dash_hit"), Color(1, 0.3, 0.3), 330)
	bala.queue_free()


# Se guarda en el dispositivo: el tutorial no se vuelve a pedir
func completar_tutorial_dash():
	tutorial_dash_activo = false
	tutorial_dash_completo = true
	guardar_logros()
	puerta.visible = true
	texto_tutorial.text = t("dash_done")


func generar_nivel_jefe():
	# Pilares para taparse de los disparos
	for celda in [Vector2i(5, 2), Vector2i(5, 3), Vector2i(5, 6), Vector2i(5, 7), Vector2i(8, 4), Vector2i(8, 5)]:
		colocar_pared(celda.x, celda.y)
	crear_jefe()


func crear_jefe():
	jefe = Area2D.new()
	jefe.add_to_group("boss")
	jefe.add_to_group("rojos")  # tocarlo quita un corazón
	jefe.position = Vector2(928, 320)
	jefe_vivo = true
	jefe_vida = jefe_vida_max
	jefe_tiempo = 0.0
	jefe_cd = 2.0

	var cuerpo = ColorRect.new()
	cuerpo.size = Vector2(200, 240)
	cuerpo.position = Vector2(-100, -120)
	cuerpo.color = color_slime()
	jefe.add_child(cuerpo)

	var brillo = ColorRect.new()
	brillo.size = Vector2(170, 22)
	brillo.position = Vector2(-85, -108)
	brillo.color = Color(1, 1, 1, 0.3)
	jefe.add_child(brillo)

	for ojo_x in [-60, 20]:
		var ojo = ColorRect.new()
		ojo.size = Vector2(40, 50)
		ojo.position = Vector2(ojo_x, -50)
		ojo.color = Color(1, 1, 1)
		jefe.add_child(ojo)
		var pupila = ColorRect.new()
		pupila.size = Vector2(18, 24)
		pupila.position = Vector2(ojo_x + 4, -38)  # mira hacia la izquierda, donde estás tú
		pupila.color = Color(0, 0, 0)
		jefe.add_child(pupila)

	var boca = ColorRect.new()
	boca.size = Vector2(100, 14)
	boca.position = Vector2(-70, 40)
	boca.color = Color(0, 0, 0, 0.7)
	jefe.add_child(boca)

	var colision = CollisionShape2D.new()
	var forma = RectangleShape2D.new()
	forma.size = Vector2(200, 240)
	colision.shape = forma
	jefe.add_child(colision)
	add_child(jefe)

	jefe_barra.color = color_slime()
	jefe_barra.size.x = 494
	jefe_barra_fondo.visible = true
	jefe_barra.visible = true
	jefe_nombre.visible = true


func procesar_jefe(delta):
	if not jefe_vivo or jefe == null or not is_instance_valid(jefe):
		return
	# Se mueve de arriba a abajo
	jefe_tiempo += delta
	jefe.position.y = 320 + sin(jefe_tiempo * 0.9) * 165

	# Lanza bloques de fuego hacia ti (3 a la vez cuando le queda la mitad de vida)
	jefe_cd -= delta
	if jefe_cd <= 0.0 and jugador != null and not reiniciando:
		var furioso = jefe_vida <= jefe_vida_max / 2
		jefe_cd = 1.0 if furioso else 1.7
		lanzar_fuego_jefe(furioso)


func lanzar_fuego_jefe(furioso: bool):
	var origen = jefe.position + Vector2(-110, 0)
	var dir = (jugador.position - origen).normalized()
	var angulos = [-0.3, 0.0, 0.3] if furioso else [0.0]
	for a in angulos:
		var fuego = crear_proyectil(origen, dir.rotated(a) * 320.0, 30, color_fuego(), "fuego_boss")
		fuego.body_entered.connect(_on_fuego_jefe_cuerpo.bind(fuego))


func _on_fuego_jefe_cuerpo(body, fuego):
	if not is_instance_valid(fuego) or fuego.is_queued_for_deletion():
		return
	if body == jugador:
		# Si estás invencible (o haces dash) el fuego te atraviesa
		if debug_activo or tiempo_invulnerable > 0 or reiniciando or dash_activo > 0 or frames_gracia > 0:
			return
		recibir_dano()
		fuego.queue_free()
	elif body is StaticBody2D:
		fuego.queue_free()  # choca con una pared


func danar_jefe(cantidad: int):
	if not jefe_vivo or jefe == null or not is_instance_valid(jefe):
		return
	jefe_vida -= cantidad
	jefe_barra.size.x = 494.0 * maxf(jefe_vida, 0) / jefe_vida_max
	# Destello al recibir un disparo
	jefe.modulate = Color(1.6, 0.8, 0.8)
	var tween = jefe.create_tween()
	tween.tween_property(jefe, "modulate", Color(1, 1, 1), 0.12)
	if jefe_vida <= 0:
		matar_jefe()


func matar_jefe():
	jefe_vivo = false
	jefe.remove_from_group("boss")
	jefe.remove_from_group("rojos")  # ya no hace daño
	for fuego in get_tree().get_nodes_in_group("fuego_boss"):
		fuego.queue_free()
	# La puerta aparece exactamente donde murió el jefe.
	puerta.position = jefe.position
	puerta.visible = true
	var tween = jefe.create_tween()
	tween.tween_property(jefe, "modulate:a", 0.0, 0.6)
	tween.tween_callback(jefe.queue_free)
	jefe_barra_fondo.visible = false
	jefe_barra.visible = false
	jefe_nombre.visible = false

	# Logro "Slime killer" (solo la primera vez)
	if not logro_slimekiller:
		logro_slimekiller = true
		guardar_logros()
		mostrar_mensaje(t("ach_slime_msg"), Color(1, 0.84, 0), 250)
		# Premio: el mod I LOVE SLIME queda desbloqueado (se instala desde Mods)
		await get_tree().create_timer(2.2).timeout
		mostrar_mensaje(t("mod_unlocked"), Color(0.4, 1, 0.4), 250)
	else:
		mostrar_mensaje(t("boss_defeated"), Color(1, 0.84, 0), 280)


# ---------- Lógica del slime ----------
func reiniciar_slime():
	slime_actual = null
	slime_tiempo = 0.0
	impulsando = false
	slimes_usados_col = {}   # los slimes gastados vuelven en el nivel nuevo
	slimes_usados_id = {}
	puertas_nivel = []
	reiniciar_romper()
	if texto_slime:
		texto_slime.visible = false
	if jugador:
		jugador.set("tiempo_impulso", 0.0)
		jugador.set("impulso", Vector2.ZERO)


func cancelar_cuenta_slime():
	slime_actual = null
	slime_tiempo = 0.0
	texto_slime.visible = false


func procesar_slime(delta):
	if jugador == null:
		return

	# Mientras sales disparado: se revisa cuándo termina el impulso
	if impulsando:
		var restante = float(jugador.get("tiempo_impulso"))
		if not vuelo_cruzo and jugador_dentro_de_pasa():
			vuelo_cruzo = true  # cruzaste un bloque fantasma: el disparo cuenta como bueno
		if restante <= 0.0:
			if jugador_dentro_de_pasa():
				jugador.set("tiempo_impulso", 0.05)  # sigue hasta salir del bloque fantasma
			else:
				terminar_impulso()
		return

	if debug_activo or reiniciando:
		cancelar_cuenta_slime()
		return

	# Direcciones que se están pulsando
	var dirs = []
	var der = Input.is_action_pressed("ui_right")
	var izq = Input.is_action_pressed("ui_left")
	var aba = Input.is_action_pressed("ui_down")
	var arr = Input.is_action_pressed("ui_up")
	if der and not izq:
		dirs.append(Vector2(1, 0))
	if izq and not der:
		dirs.append(Vector2(-1, 0))
	if aba and not arr:
		dirs.append(Vector2(0, 1))
	if arr and not aba:
		dirs.append(Vector2(0, -1))

	# ¿Estás tocando un slime y empujando hacia él?
	var slime_tocado: Node = null
	var dir_tocada = Vector2.ZERO
	for d in dirs:
		for s in get_tree().get_nodes_in_group("slimes"):
			if s.is_queued_for_deletion():
				continue
			var rel = s.position + Vector2(tamaño_bloque / 2, tamaño_bloque / 2) - jugador.position
			var toca = false
			if d.x != 0:
				toca = absf(rel.y) < 40 and absf(rel.x) <= 60 and signf(rel.x) == d.x
			else:
				toca = absf(rel.x) < 40 and absf(rel.y) <= 60 and signf(rel.y) == d.y
			if toca:
				slime_tocado = s
				dir_tocada = d
				break
		if slime_tocado != null:
			break

	# Dejaste de empujar: si cargaste al menos 1 s, sales disparado con esa fuerza
	if slime_tocado == null:
		if slime_actual != null and slime_tiempo >= 1.0:
			lanzar_jugador()
		else:
			cancelar_cuenta_slime()
		return

	# Cargando: la cuenta sube hasta 3 s
	if slime_tocado != slime_actual or dir_tocada != slime_dir:
		slime_actual = slime_tocado
		slime_dir = dir_tocada
		slime_tiempo = 0.0
	slime_tiempo = minf(slime_tiempo + delta, tiempo_slime)
	texto_slime.visible = true
	texto_slime.text = str(int(slime_tiempo))
	texto_slime.position = jugador.position + Vector2(-10, -80)

	if slime_tiempo >= tiempo_slime:
		lanzar_jugador()


# El slime te dispara hacia el lado contrario. La fuerza depende de los segundos cargados (1, 2 o 3)
# Resultado de cada disparo de slime: cuenta para "Sticky situation" (slimes seguidos sin fallar)
func registrar_resultado_vuelo():
	if debug_activo or reiniciando or not en_nivel_con_slimes():
		vuelo_cruzo = false
		return
	if vuelo_cruzo:
		racha_slime += 1
		if racha_slime >= RACHA_PARA_LOGRO and not logro_sticky:
			logro_sticky = true
			guardar_logros()
			mostrar_mensaje(t("ach_sticky_msg"), Color(1, 0.84, 0), 250)
		elif racha_slime % 10 == 0 and racha_slime < RACHA_PARA_LOGRO:
			mostrar_mensaje(t("sticky_progress") % [racha_slime, RACHA_PARA_LOGRO], Color(0.4, 1, 0.4), 330)
	else:
		racha_slime = 0  # te quedaste corto: la racha vuelve a empezar
	vuelo_cruzo = false


# Niveles con slimes que se empujan: 26 a 35 y 41 a 45
func en_nivel_con_slimes() -> bool:
	return (nivel_actual >= nivel_slime and nivel_actual < nivel_armas) or nivel_actual >= nivel_slime2


func lanzar_jugador():
	var fuerza = clampi(int(slime_tiempo), 1, 3)
	var duracion = float(tiempos_impulso[fuerza - 1])
	var centro = slime_actual.position + Vector2(tamaño_bloque / 2, tamaño_bloque / 2)
	var usado = slime_actual  # para gastarlo después (solo niveles 41 a 45)
	# Te alineamos con el slime para que el disparo pase justo por el bloque fantasma
	if slime_dir.x != 0:
		jugador.position.y = centro.y
	else:
		jugador.position.x = centro.x
	jugador.set("impulso", -slime_dir * velocidad_impulso)
	jugador.set("tiempo_impulso", duracion)
	impulsando = true
	vuelo_cruzo = false
	cancelar_cuenta_slime()

	# Niveles nuevos (41 a 45): el slime sirve una sola vez
	if nivel_actual >= nivel_slime2:
		consumir_slime(usado)

	# Mientras vuelas atraviesas los bloques fantasma
	for pasa in get_tree().get_nodes_in_group("pasas"):
		if pasa is PhysicsBody2D:
			jugador.add_collision_exception_with(pasa)

	if nivel_actual == nivel_slime:
		texto_tutorial.text = t("tut_ghost")


func terminar_impulso():
	impulsando = false
	registrar_resultado_vuelo()
	if debug_activo:
		return  # con debug los fantasmas siempre se atraviesan
	for pasa in get_tree().get_nodes_in_group("pasas"):
		if pasa is PhysicsBody2D and not pasa.is_queued_for_deletion():
			jugador.remove_collision_exception_with(pasa)


func jugador_dentro_de_pasa() -> bool:
	var caja_jugador = Rect2(jugador.position - Vector2(25, 25), Vector2(50, 50)).grow(2)
	for pasa in get_tree().get_nodes_in_group("pasas"):
		if pasa.is_queued_for_deletion():
			continue
		var caja = Rect2(pasa.position, Vector2(tamaño_bloque, tamaño_bloque))
		if caja_jugador.intersects(caja):
			return true
	return false


# ---------- Slimes de 1 uso, romper paredes y logro "Rompe piedras" (niveles 41 a 45) ----------
# El slime desaparece después de dispararte. Se anota su columna para saber que
# el muro de esa sala ya se puede romper.
func consumir_slime(s: Node):
	if s == null or not is_instance_valid(s):
		return
	slimes_usados_col[int(round(s.position.x / tamaño_bloque))] = true
	if s.has_meta("sid"):
		slimes_usados_id[int(s.get_meta("sid"))] = true
	s.remove_from_group("slimes")
	s.set_deferred("collision_layer", 0)
	var tween = s.create_tween()
	tween.tween_property(s, "modulate:a", 0.0, 0.3)
	tween.tween_callback(s.queue_free)


# Un muro se puede romper solo si el slime de su sala ya se gastó (así no te saltas el reto)
func pared_rompible(p: Node) -> bool:
	var col = int(round(p.position.x / tamaño_bloque))
	if p.has_meta("terreno"):
		return true  # el terreno suelto se rompe siempre, sin gastar slime
	if p.has_meta("sid"):  # muros de las salas de slime (niveles 41 a 45)
		return accesorio_activo == "minero" or slimes_usados_id.has(int(p.get_meta("sid")))
	if accesorio_activo == "minero":
		# Con el pico: en los niveles con slimes, bloques infinitos; en los normales, solo 3 por nivel
		if p is CollisionObject2D and p.collision_layer == 0:
			return false  # los bloques traspasables no se rompen
		return en_nivel_con_slimes() or picados_nivel < PICOS_POR_NIVEL
	var k = puertas_nivel.find(col)
	if k < 0:
		return false
	if accesorio_activo == "minero":
		return true  # con el pico no hace falta gastar el slime antes
	var col_slime = 0 if k == 0 else int(puertas_nivel[k - 1]) + 1
	return slimes_usados_col.has(col_slime)


func reiniciar_romper():
	pared_golpeada = null
	golpes_pared = 0
	golpe_listo = true
	empujando_pared = false
	tiempo_golpe = 0.0


# Empuja una pared, retrocede, vuelve a empujar... al 3.er golpe el bloque se rompe
func procesar_romper(delta):
	if jugador == null or impulsando or reiniciando or debug_activo:
		return
	tiempo_golpe += delta
	var d = direccion_pulsada()
	var candidatos = []
	if d.x != 0:
		candidatos.append(Vector2(signf(d.x), 0))
	if d.y != 0:
		candidatos.append(Vector2(0, signf(d.y)))

	var pared: Node = null
	var dir_pared = Vector2.ZERO
	for c in candidatos:
		for p in get_tree().get_nodes_in_group("paredes"):
			if p.is_queued_for_deletion() or not pared_rompible(p):
				continue
			var rel = p.position + Vector2(tamaño_bloque / 2.0, tamaño_bloque / 2.0) - jugador.position
			var toca = false
			if c.x != 0:
				toca = absf(rel.y) < 40 and absf(rel.x) <= 60 and signf(rel.x) == c.x
			else:
				toca = absf(rel.x) < 40 and absf(rel.y) <= 60 and signf(rel.y) == c.y
			if toca:
				pared = p
				dir_pared = c
				break
		if pared != null:
			break

	if pared != null:
		if not empujando_pared:  # se cuenta un golpe cada vez que vuelves a empujar
			if pared != pared_golpeada:
				pared_golpeada = pared
				golpes_pared = 0
				golpe_listo = true
			if golpe_listo:
				golpes_pared += 1
				golpe_listo = false
				tiempo_golpe = 0.0
				pared.modulate = Color(1.8, 0.8, 0.8)
				pared.create_tween().tween_property(pared, "modulate", Color(1, 1, 1), 0.15)
				if golpes_pared >= golpes_necesarios():
					romper_pared(pared)
					reiniciar_romper()
					return
		empujando_pared = true
		dir_golpe = dir_pared
	else:
		empujando_pared = false
		if pared_golpeada != null:
			# Hay que retroceder (ir en dirección contraria) entre golpe y golpe
			if d != Vector2.ZERO and d.dot(dir_golpe) < 0:
				golpe_listo = true
			if tiempo_golpe > 2.5:
				reiniciar_romper()


# Con el pico (accesorio Minero) rompes cada bloque con un golpe menos: 3 -> 2
func golpes_necesarios() -> int:
	if accesorio_activo == "minero":
		return maxi(1, golpes_para_romper - 1)
	return golpes_para_romper


func romper_pared(p: Node):
	var pos = p.position
	p.remove_from_group("paredes")
	p.queue_free()
	crear_polvo(pos)
	piedras_rotas += 1
	# Logro "Rompe piedras": 20 bloques en total (en un solo nivel o sumando varios)
	if piedras_rotas >= PIEDRAS_PARA_LOGRO and not logro_piedras:
		logro_piedras = true
		mostrar_mensaje(t("ach_piedras_msg"), Color(1, 0.84, 0), 260)
	# Logro "Minero": 100 bloques en total. Desbloquea el mod Minero (un pico junto al personaje)
	if piedras_rotas >= PIEDRAS_PARA_MINERO and not logro_minero:
		logro_minero = true
		mostrar_mensaje(t("ach_minero_msg"), Color(1, 0.84, 0), 260)
	animar_pico()
	if accesorio_activo == "minero" and not en_nivel_con_slimes():
		picados_nivel += 1
		var quedan = maxi(PICOS_POR_NIVEL - picados_nivel, 0)
		mostrar_mensaje(t("pico_quedan") % quedan, Color(0.8, 0.8, 0.8), 300)
	guardar_logros()


# Cuadritos que salen volando cuando se rompe un bloque
func crear_polvo(pos: Vector2):
	for i in range(6):
		var f = ColorRect.new()
		f.size = Vector2(12, 12)
		f.color = Color(0.85, 0.85, 0.85)
		f.position = pos + Vector2(randf_range(10, 40), randf_range(10, 40))
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(f)
		var tw = f.create_tween().set_parallel(true)
		tw.tween_property(f, "position", f.position + Vector2(randf_range(-40, 40), randf_range(-40, 40)), 0.35)
		tw.tween_property(f, "modulate:a", 0.0, 0.35)
		tw.chain().tween_callback(f.queue_free)


# ==========================================
# FUNCIONES DE CREACIÓN DE ELEMENTOS
# ==========================================
func colocar_pared(x, y, traspasable = false):
	var nueva_pared = plantilla_pared.instantiate()
	nueva_pared.add_to_group("paredes")
	nueva_pared.position = Vector2(x * tamaño_bloque, y * tamaño_bloque)
	if traspasable:
		# Se ve igual que una pared, pero sin colisión: el jugador la atraviesa
		if nueva_pared is CollisionObject2D:
			nueva_pared.collision_layer = 0
			nueva_pared.collision_mask = 0
		for hijo in nueva_pared.get_children():
			if hijo is CollisionShape2D:
				hijo.set_deferred("disabled", true)

	# Mod activo: color y carita encima del bloque blanco
	var skin = obtener_skin(false)
	if skin != null:
		poner_skin(nueva_pared, skin)
	add_child(nueva_pared)
	return nueva_pared


# Doble pulsación de flecha arriba (en menos de 0.5 s) en el nivel 10:
# el bloque traspasable empieza a brillar
func _input(event):
	# E: abrir o cerrar la mochila (Esc también la cierra)
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E and not (get_viewport().gui_get_focus_owner() is LineEdit):
		alternar_mochila()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and mochila_capa != null:
		cerrar_mochila()
		get_viewport().set_input_as_handled()
		return

	# Q (PC): comerse un sándwich de la mochila
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_Q:
		if not (get_viewport().gui_get_focus_owner() is LineEdit):
			usar_sandwich()
		return

	# Shift (PC): dash hacia la dirección que estás pulsando
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SHIFT:
		intentar_dash()
		return

	# Esc: abre el menú de pausa (en PC)
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		abrir_pausa()
		get_viewport().set_input_as_handled()
		return

	# Tecla Z: abre la consola, pero solo si el dispositivo real es un computador (PC, Mac o Linux)
	# y el nombre de usuario es el del dueño. No depende de la opción PC/TELÉFONO elegida en el menú.
	if OS.has_feature("pc") and tiene_consola() and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_Z:
		abrir_consola()
		get_viewport().set_input_as_handled()  # que la "z" no se escriba en el cuadro
		return

	# Teclado (PC). En teléfonos lo registra el botón táctil de arriba.
	if event is InputEventKey and event.is_action_pressed("ui_up") and not event.is_echo():
		registrar_toque_arriba()


# ==========================================
# MENÚ DE PAUSA Y PARTIDA GUARDADA
# ==========================================
# Botón de dos rayitas "||" arriba a la derecha (solo se ve en la opción de teléfono)
func crear_boton_pausa():
	boton_pausa = Button.new()
	boton_pausa.custom_minimum_size = Vector2(64, 64)
	boton_pausa.position = Vector2(1070, 20)
	boton_pausa.visible = false
	for i in range(2):
		var raya = ColorRect.new()
		raya.color = Color(1, 1, 1)
		raya.size = Vector2(9, 30)
		raya.position = Vector2(17 + i * 21, 17)
		raya.mouse_filter = Control.MOUSE_FILTER_IGNORE
		boton_pausa.add_child(raya)
	boton_pausa.pressed.connect(abrir_pausa)
	capa_interfaz.add_child(boton_pausa)


func abrir_pausa():
	# No se abre en menús, consola o pantalla final (el juego ya está en pausa)
	if get_tree().paused or pausa_capa != null or not partida_en_curso:
		return
	if mp.get("en_carrera", false):
		# En carrera el reloj no se detiene: solo se congela tu personaje
		if jugador:
			jugador.set_physics_process(false)
	else:
		get_tree().paused = true

	pausa_capa = CanvasLayer.new()
	pausa_capa.layer = 105
	pausa_capa.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(pausa_capa)

	# Nodo que escucha la tecla Esc para volver a jugar (el juego principal está en pausa)
	var escucha = Node.new()
	var guion = GDScript.new()
	guion.source_code = """
extends Node
signal cerrar
var t0 = Time.get_ticks_msec()

func _input(event):
	if Time.get_ticks_msec() - t0 < 250:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		cerrar.emit()
"""
	guion.reload()
	escucha.set_script(guion)
	escucha.connect("cerrar", cerrar_pausa)
	pausa_capa.add_child(escucha)

	var fondo = ColorRect.new()
	fondo.color = Color(0, 0, 0, 0.75)
	pausa_capa.add_child(fondo)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var centro = CenterContainer.new()
	pausa_capa.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var caja = VBoxContainer.new()
	caja.add_theme_constant_override("separation", 20)
	centro.add_child(caja)

	var titulo = Label.new()
	titulo.text = t("paused")
	titulo.add_theme_font_size_override("font_size", 64)
	titulo.modulate = Color(0, 0.6, 1)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(titulo)

	var seguir = Button.new()
	seguir.text = t("resume")
	seguir.custom_minimum_size = Vector2(320, 80)
	seguir.add_theme_font_size_override("font_size", 40)
	seguir.pressed.connect(cerrar_pausa)
	caja.add_child(seguir)

	var salir = Button.new()
	salir.text = t("exit_game")
	salir.custom_minimum_size = Vector2(320, 80)
	salir.add_theme_font_size_override("font_size", 40)
	salir.pressed.connect(_on_salir_de_partida)
	caja.add_child(salir)

	var aviso = Label.new()
	var nota_pausa = t("pause_note")
	if mp.get("en_carrera", false):
		nota_pausa = t("pvp_pause_note") if mp.get("pvp", false) else t("mp_pause_note")
	aviso.text = nota_pausa
	aviso.add_theme_font_size_override("font_size", 20)
	aviso.modulate = Color(0.6, 0.6, 0.6)
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(aviso)

	seguir.grab_focus.call_deferred()


func cerrar_pausa():
	if pausa_capa == null:
		return
	pausa_capa.queue_free()
	pausa_capa = null
	if mp.get("en_carrera", false):
		if jugador and not mp_congelado and (not mp.get("pvp", false) or pvp_vivo):
			jugador.set_physics_process(true)
	else:
		get_tree().paused = false


# EXIT: guarda la partida y vuelve al menú principal
func _on_salir_de_partida():
	if mp.get("activo", false):
		mp_salir()
		return
	guardar_partida()
	partida_en_curso = false
	_volver_al_menu()


func guardar_partida():
	if mp.get("activo", false):
		return  # en multijugador no se guarda
	var archivo = ConfigFile.new()
	archivo.set_value("partida", "dispositivo", dispositivo_actual)
	archivo.set_value("partida", "nivel", nivel_actual)
	archivo.set_value("partida", "corazones", corazones)
	archivo.set_value("partida", "dorado", tiene_dorado)
	archivo.set_value("partida", "dano_rojos", dano_en_rojos)
	archivo.set_value("partida", "dano_rojos2", dano_en_rojos2)
	archivo.set_value("partida", "limpia", run_limpia)
	archivo.set_value("partida", "sandwiches", sandwiches)
	archivo.set_value("partida", "mochila_linterna", mochila_linterna)
	archivo.save(ARCHIVO_PARTIDA)


func existe_partida_guardada(dispositivo: String) -> bool:
	var archivo = ConfigFile.new()
	if archivo.load(ARCHIVO_PARTIDA) != OK:
		return false
	return archivo.get_value("partida", "dispositivo", "") == dispositivo \
		and int(archivo.get_value("partida", "nivel", 1)) > 1


func cargar_partida():
	var archivo = ConfigFile.new()
	if archivo.load(ARCHIVO_PARTIDA) != OK:
		return
	nivel_actual = int(archivo.get_value("partida", "nivel", 1))
	tiene_dorado = archivo.get_value("partida", "dorado", false)
	corazones_max = 4 if tiene_dorado else 3
	corazones = clampi(int(archivo.get_value("partida", "corazones", 3)), 1, corazones_max)
	dano_en_rojos = archivo.get_value("partida", "dano_rojos", false)
	dano_en_rojos2 = archivo.get_value("partida", "dano_rojos2", false)
	run_limpia = archivo.get_value("partida", "limpia", true)
	sandwiches = int(archivo.get_value("partida", "sandwiches", 0))
	mochila_linterna = archivo.get_value("partida", "mochila_linterna", false)
	actualizar_sandwich_hud()
	corazones_visuales[3].visible = tiene_dorado
	texto_nivel.text = t("level") + ": " + str(nivel_actual)
	actualizar_corazones()


# Si se cierra la ventana o la app pasa a segundo plano jugando, también se guarda
func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		guardar_logros()  # guarda el mod activo, los logros y el nombre aunque no estés jugando
		if partida_en_curso:
			guardar_partida()


# ==========================================
# CONSOLA DE COMANDOS (tecla Z) Y MODO DEBUG
# ==========================================
# Comando "DeBug": activa/desactiva atravesar paredes y fuego sin recibir daño.
func abrir_consola():
	# Solo el dueño tiene consola
	if not tiene_consola():
		return
	# No se abre en los menús ni en la pantalla final (el juego está en pausa) ni si ya está abierta.
	# Sí se abre en la sala del multijugador. En multijugador NO pausa el juego (los demás siguen jugando).
	if consola_capa != null or (get_tree().paused and not mp_en_lobby):
		return
	consola_pausa_previa = get_tree().paused
	consola_en_mp = mp.get("activo", false)
	if consola_en_mp:
		if jugador and not mp_en_lobby:
			jugador.set_physics_process(false)  # mientras escribes, tu personaje no se mueve
	else:
		get_tree().paused = true

	consola_capa = CanvasLayer.new()
	consola_capa.layer = 110
	consola_capa.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(consola_capa)

	var fondo = ColorRect.new()
	fondo.color = Color(0, 0, 0, 0.65)
	consola_capa.add_child(fondo)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var centro = CenterContainer.new()
	consola_capa.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var caja = VBoxContainer.new()
	caja.add_theme_constant_override("separation", 14)
	centro.add_child(caja)

	var titulo = Label.new()
	titulo.text = t("console")
	titulo.add_theme_font_size_override("font_size", 40)
	titulo.modulate = Color(0, 0.6, 1)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(titulo)

	var linea = LineEdit.new()
	linea.placeholder_text = t("console_hint")
	linea.custom_minimum_size = Vector2(420, 56)
	linea.add_theme_font_size_override("font_size", 28)
	linea.text_submitted.connect(_on_comando)
	linea.gui_input.connect(_on_consola_tecla)  # Esc cierra la consola
	caja.add_child(linea)

	consola_aviso = Label.new()
	consola_aviso.add_theme_font_size_override("font_size", 22)
	consola_aviso.modulate = Color(1, 0.3, 0.3)
	consola_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(consola_aviso)

	var cerrar = Button.new()
	cerrar.text = t("close")
	cerrar.custom_minimum_size = Vector2(200, 50)
	cerrar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cerrar.add_theme_font_size_override("font_size", 26)
	cerrar.pressed.connect(cerrar_consola)
	caja.add_child(cerrar)

	linea.grab_focus.call_deferred()


func _on_consola_tecla(event):
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		cerrar_consola()


func cerrar_consola():
	if consola_capa == null:
		return
	consola_capa.queue_free()
	consola_capa = null
	get_tree().paused = consola_pausa_previa
	if consola_en_mp and jugador and not mp_en_lobby and not mp_congelado and not mp.get("espectando", false) \
			and (not mp.get("pvp", false) or pvp_vivo):
		jugador.set_physics_process(true)


func _on_comando(texto: String):
	# "bots" llena todos los huecos libres de la sala con bots (para sacar uno: botón Expulsar)
	var bruto = texto.strip_edges().to_lower()
	var comando_bots = bruto.replace(" ", "").replace("_", "").replace("-", "")
	if bruto == "bots":
		if not mp.get("activo", false) or not mp.get("dentro", false):
			consola_aviso.modulate = Color(1, 0.3, 0.3)
			consola_aviso.text = t("bot_solo_sala")
			return
		if mp.host:
			mp_bot_resultado(mp_llenar_bots())
		else:
			mp_pedir_bot.rpc_id(1)
		return
	if comando_bots in ["boteasy", "botmedium", "bothard"]:
		if mp.get("activo", false) and not mp.host:
			consola_aviso.text = "Solo el host cambia la dificultad"
			return
		bots_dificultad = comando_bots.trim_prefix("bot")
		mp_bot_resultado("BOTS: " + bots_dificultad.to_upper())
		return
	# "NOMBRE comando": permite dirigir comandos a jugadores reales y bots.
	# Los bots no tienen peer de red: el host modifica su simulación directamente.
	var partes = texto.strip_edges().split(" ", false)
	if partes.size() >= 2 and mp.get("nombres", {}).size() > 1 and multiplayer.has_multiplayer_peer():
		var comando_otro = texto.strip_edges().substr(partes[0].length()).strip_edges()
		for id in mp.nombres:
			if int(id) == multiplayer.get_unique_id() or str(mp.nombres[id]).to_upper() != partes[0].to_upper():
				continue
			if int(id) < 0:
				if not mp.get("host", false):
					consola_aviso.modulate = Color(1, 0.3, 0.3)
					consola_aviso.text = t("bot_no_ahora")
					return
				var c_bot = comando_otro.strip_edges().to_lower()
				var numero_bot = c_bot.trim_prefix("tp").strip_edges()
				if numero_bot.is_valid_int() and mp.get("en_carrera", false) and not mp.get("pvp", false):
					var nivel_bot = int(numero_bot)
					if nivel_bot >= 1 and nivel_bot <= int(mp.meta) and mp_pos_llegada(int(id)) < 0:
						if mp_tp_bot(int(id), nivel_bot):
							cerrar_consola()
							mostrar_mensaje("%s: tp %d" % [str(mp.nombres[id]), nivel_bot], Color(0.4, 0.8, 1), 420)
							return
				consola_aviso.modulate = Color(1, 0.3, 0.3)
				consola_aviso.text = t("unknown_cmd") % int(mp.meta if mp.get("en_carrera", false) else nivel_final)
				return
			if int(id) > 0:
				mp_comando_remoto.rpc_id(int(id), comando_otro)
				cerrar_consola()
				mostrar_mensaje("%s: %s" % [str(mp.nombres[id]), comando_otro], Color(0.4, 0.8, 1), 420)
				return
	# No importa cómo se escriba (debug, DEBUG, DeBug...)
	if texto.strip_edges().to_lower() == "debug":
		debug_activo = not debug_activo
		aplicar_debug()
		cerrar_consola()
		if debug_activo:
			mostrar_mensaje("DEBUG: ON", Color(0.3, 1, 0.3), 440)
		else:
			mostrar_mensaje("DEBUG: OFF", Color(1, 0.4, 0.4), 440)
	elif texto.strip_edges().to_lower() == "sss":
		desbloquear_todos_logros()
	elif texto.strip_edges().to_lower() == "rojo":
		# prueba: fuerza la puerta roja en el nivel 1
		puerta_roja_activa = true
		puerta_roja_entrando = false
		puerta_k_activa = false
		teletransportar_a_nivel(1)
	elif texto.strip_edges().to_lower() == "kkk":
		# prueba: fuerza la puerta dorada en el nivel 1
		puerta_k_activa = true
		puerta_k_entrando = false
		puerta_roja_activa = false
		teletransportar_a_nivel(1)
	else:
		# Un número (o "tp 12") te teletransporta a ese nivel
		var numero = texto.strip_edges().to_lower().trim_prefix("tp").strip_edges()
		var limite_tp = int(mp.meta) if mp.get("en_carrera", false) and not mp.get("pvp", false) else nivel_final
		if numero.is_valid_int() and int(numero) >= 1 and int(numero) <= limite_tp and (not mp.get("en_carrera", false) or not mp.get("pvp", false)):
			teletransportar_a_nivel(int(numero))
		else:
			consola_aviso.text = t("unknown_cmd") % limite_tp


# Comando de consola mandado por el dueño a otro jugador (solo se acepta si viene del dueño)
@rpc("any_peer", "call_remote", "reliable")
func mp_comando_remoto(comando: String):
	var emisor = multiplayer.get_remote_sender_id()
	if str(mp.get("nombres", {}).get(emisor, "")) != NOMBRE_DUENO:
		return
	var c = comando.strip_edges().to_lower()
	if c == "sss":
		desbloquear_todos_logros()  # también se guarda en su dispositivo
	elif c == "debug":
		debug_activo = not debug_activo
		aplicar_debug()
		mostrar_mensaje("DEBUG: ON" if debug_activo else "DEBUG: OFF", Color(0.3, 1, 0.3), 440)
	else:
		var numero = c.trim_prefix("tp").strip_edges()
		var limite_tp = int(mp.meta) if mp.get("en_carrera", false) and not mp.get("pvp", false) else nivel_final
		if numero.is_valid_int() and int(numero) >= 1 and int(numero) <= limite_tp and (not mp.get("en_carrera", false) or not mp.get("pvp", false)):
			teletransportar_a_nivel(int(numero))


# Salta directamente a un nivel (solo desde la consola)
func teletransportar_a_nivel(nivel: int):
	cerrar_consola()
	nivel_actual = nivel
	texto_nivel.text = t("level") + ": " + str(nivel_actual)
	# Saltarte el nivel 11 cuenta como no haberlo jugado: no se puede ganar Hitbox master así
	if nivel_actual > nivel_lento_desde and nivel_actual <= nivel_lento_hasta:
		dano_en_rojos = true
	if nivel_actual > nivel_memoria and nivel_actual <= nivel_lento2_hasta:
		dano_en_rojos2 = true  # lo mismo para Hitbox master II (te saltaste el nivel 21)
	generar_mapa_procedural.call_deferred()
	mostrar_mensaje.call_deferred(t("tp_msg") % nivel, Color(0.4, 0.8, 1), 430)


# Comando "sss": desbloquea todos los logros
func desbloquear_todos_logros():
	logro_end = true
	logro_gold = true
	logro_modder = true
	logro_hitbox = true
	logro_hitbox2 = true
	logro_door = true
	logro_slimekiller = true
	logro_piedras = true
	logro_minero = true
	logro_pistolas = true
	logro_sticky = true
	kkk_desbloqueado = true
	logro_mochila = true
	piedras_rotas = maxi(piedras_rotas, PIEDRAS_PARA_LOGRO)
	guardar_logros()
	cerrar_consola()
	mostrar_mensaje(t("all_ach"), Color(1, 0.84, 0), 220)


# Con debug activo el jugador ignora las paredes y los bloques negros
# (los bloques rojos no le hacen daño: se revisa en _physics_process)
func aplicar_debug():
	if jugador == null:
		return
	var solidos = get_tree().get_nodes_in_group("paredes") + get_tree().get_nodes_in_group("negros") \
		+ get_tree().get_nodes_in_group("pasas") + get_tree().get_nodes_in_group("slimes")
	for bloque in solidos:
		if bloque is PhysicsBody2D and not bloque.is_queued_for_deletion():
			if debug_activo:
				jugador.add_collision_exception_with(bloque)
			else:
				jugador.remove_collision_exception_with(bloque)
	texto_debug.visible = debug_activo


func registrar_toque_arriba():
	var ahora = Time.get_ticks_msec()
	if ahora - ultimo_toque_arriba <= 500:
		revelar_secreto()
		ultimo_toque_arriba = -10000
	else:
		ultimo_toque_arriba = ahora


func revelar_secreto():
	if nivel_actual != 10 or not hay_secreto or tiene_dorado:
		return
	# Si ya está brillando, no creamos otro
	for brillo in get_tree().get_nodes_in_group("brillos"):
		if is_instance_valid(brillo) and not brillo.is_queued_for_deletion():
			return

	var brillo = ColorRect.new()
	brillo.add_to_group("brillos")
	brillo.add_to_group("dorados")  # se borra junto con el nivel
	brillo.size = Vector2(tamaño_bloque, tamaño_bloque)
	brillo.position = Vector2(celda_secreta.x * tamaño_bloque, celda_secreta.y * tamaño_bloque)
	brillo.color = Color(1, 0.9, 0.2, 0.55)
	brillo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(brillo)

	# Pulso brillante continuo
	var tween = brillo.create_tween().set_loops()
	tween.tween_property(brillo, "modulate:a", 0.25, 0.4)
	tween.tween_property(brillo, "modulate:a", 1.0, 0.4)


func crear_corazon_dorado(celda: Vector2i):
	var area = Area2D.new()
	area.add_to_group("dorados")
	area.position = Vector2((celda.x + 0.5) * tamaño_bloque, (celda.y + 0.5) * tamaño_bloque)

	var corazon = crear_corazon(Vector2.ZERO)
	corazon.color = Color(1, 0.84, 0)
	corazon.scale = Vector2(1.3, 1.3)

	var colision = CollisionShape2D.new()
	var forma = CircleShape2D.new()
	forma.radius = 26
	colision.shape = forma

	area.add_child(corazon)
	area.add_child(colision)
	area.body_entered.connect(_on_dorado_tocado.bind(area))
	add_child(area)


func _on_dorado_tocado(body, area):
	if body != jugador or tiene_dorado:
		return
	tiene_dorado = true
	corazones_max = 4
	corazones = 4
	corazones_visuales[3].visible = true
	actualizar_corazones()
	area.queue_free()

	# Logro "Gold": se guarda en el dispositivo
	var primera_vez = not logro_gold
	logro_gold = true
	guardar_logros()

	if primera_vez:
		mostrar_mensaje(t("gold_heart_ach"), Color(1, 0.84, 0), 250)
	else:
		mostrar_mensaje(t("gold_heart"), Color(1, 0.84, 0), 400)


func colocar_bloque_rojo(x, y):
	var area = Area2D.new()
	area.add_to_group("rojos")
	area.position = Vector2(x * tamaño_bloque, y * tamaño_bloque)

	var grafico = ColorRect.new()
	grafico.size = Vector2(tamaño_bloque, tamaño_bloque)
	grafico.color = Color(0.9, 0.05, 0.05)

	var colision = CollisionShape2D.new()
	var forma = RectangleShape2D.new()
	forma.size = Vector2(tamaño_bloque, tamaño_bloque)
	colision.shape = forma
	colision.position = Vector2(tamaño_bloque / 2, tamaño_bloque / 2)

	area.add_child(grafico)
	area.add_child(colision)

	# Mod activo: otro color (y carita) para los bloques rojos
	var skin = obtener_skin(true)
	if skin != null:
		poner_skin(area, skin)
	add_child(area)


# ==========================================
# OSCURIDAD: LUZ, LINTERNA Y BLOQUES NEGROS
# ==========================================
func crear_textura_luz() -> GradientTexture2D:
	var gradiente = Gradient.new()
	gradiente.set_color(0, Color(1, 1, 1, 1))
	gradiente.set_color(1, Color(1, 1, 1, 0))
	var textura = GradientTexture2D.new()
	textura.gradient = gradiente
	textura.fill = GradientTexture2D.FILL_RADIAL
	textura.fill_from = Vector2(0.5, 0.5)
	textura.fill_to = Vector2(1.0, 0.5)
	textura.width = 512
	textura.height = 512
	return textura


# Luz pequeña sin linterna, luz grande con linterna (solo en niveles oscuros)
func actualizar_luz():
	if luz_jugador == null:
		return
	luz_jugador.enabled = nivel_es_oscuro()
	# En los niveles de memoria (21 a 25) la luz siempre es pequeña: hay que recordar el mapa
	if tiene_linterna and not en_nivel_memoria():
		luz_jugador.texture_scale = 1.1
	else:
		luz_jugador.texture_scale = 0.35


func crear_linterna(celda: Vector2i):
	var area = Area2D.new()
	area.add_to_group("linternas")
	area.position = Vector2((celda.x + 0.5) * tamaño_bloque, (celda.y + 0.5) * tamaño_bloque)

	var grafico = ColorRect.new()
	grafico.size = Vector2(20, 28)
	grafico.position = Vector2(-10, -14)
	grafico.color = Color(1, 0.95, 0.4)

	# Brillo suave para poder verla de lejos en la oscuridad
	var brillo = PointLight2D.new()
	brillo.texture = crear_textura_luz()
	brillo.texture_scale = 0.18
	brillo.energy = 1.5
	brillo.color = Color(1, 0.95, 0.5)

	var colision = CollisionShape2D.new()
	var forma = CircleShape2D.new()
	forma.radius = 24
	colision.shape = forma

	area.add_child(grafico)
	area.add_child(brillo)
	area.add_child(colision)
	area.body_entered.connect(_on_linterna_tomada.bind(area))
	add_child(area)
	# Con la mochila, al llegar al primer nivel con linterna la guardas para siempre: ya no hay que buscarla
	if accesorio_activo == "mochila":
		mochila_linterna = true
		(func(): _on_linterna_tomada(jugador, area)).call_deferred()


func _on_linterna_tomada(body, area):
	if body != jugador or tiene_linterna:
		return
	tiene_linterna = true
	if impulsando:
		vuelo_cruzo = true  # llegaste a la linterna volando: el disparo cuenta como bueno
	area.queue_free()

	# Con la linterna los bloques negros dejan de bloquearte (y se ven apenas)
	for negro in get_tree().get_nodes_in_group("negros"):
		negro.set_deferred("collision_layer", 0)
		negro.set_deferred("collision_mask", 0)
		for hijo in negro.get_children():
			if hijo is ColorRect:
				hijo.color = Color(0.18, 0.18, 0.22)

	actualizar_luz()

	if en_nivel_memoria():
		# Niveles 21 a 25: se ve todo el mapa durante unos segundos para memorizarlo
		tiempo_revelado = tiempo_memoria
		oscuridad.color = Color(1, 1, 1)
		texto_memoria.visible = true
	else:
		mostrar_mensaje(t("lantern_found"), Color(1, 1, 0.6), 340)


func crear_bloque_negro(x, y):
	var cuerpo = StaticBody2D.new()
	cuerpo.add_to_group("negros")
	cuerpo.position = Vector2(x * tamaño_bloque, y * tamaño_bloque)

	# Negro sobre fondo negro: no se ve, pero bloquea el paso
	var grafico = ColorRect.new()
	grafico.size = Vector2(tamaño_bloque, tamaño_bloque)
	grafico.color = Color(0, 0, 0)

	var colision = CollisionShape2D.new()
	var forma = RectangleShape2D.new()
	forma.size = Vector2(tamaño_bloque, tamaño_bloque)
	colision.shape = forma
	colision.position = Vector2(tamaño_bloque / 2, tamaño_bloque / 2)

	cuerpo.add_child(grafico)
	cuerpo.add_child(colision)
	add_child(cuerpo)


func crear_puerta_meta():
	puerta = Area2D.new()
	puerta.name = "PuertaMeta"

	var grafico = ColorRect.new()
	grafico.size = Vector2(32, 64)
	grafico.color = Color(0, 0.6, 1)

	var colision = CollisionShape2D.new()
	var forma = RectangleShape2D.new()
	forma.size = Vector2(32, 64)
	colision.shape = forma

	puerta.add_child(grafico)
	puerta.add_child(colision)
	puerta.position = Vector2((columnas - 1) * tamaño_bloque, 5 * tamaño_bloque)

	# Pulso suave de la puerta de meta: decorativo, sin alterar su colisión.
	var pulso_puerta = grafico.create_tween().set_loops()
	pulso_puerta.tween_property(grafico, "modulate", Color(0.72, 0.92, 1.0, 1.0), 0.85).set_trans(Tween.TRANS_SINE)
	pulso_puerta.tween_property(grafico, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.85).set_trans(Tween.TRANS_SINE)

	puerta.body_entered.connect(_on_puerta_tocada)
	add_child(puerta)


# ==========================================
# LÓGICA DE PROGRESIÓN DE NIVELES
# ==========================================
func _on_puerta_tocada(body):
	if body == jugador:
		# En los niveles oscuros la puerta solo sirve con la linterna
		if nivel_es_oscuro() and not tiene_linterna:
			mostrar_mensaje(t("need_lantern"), Color(1, 0.3, 0.3), 330)
			return
		# En el nivel 39 la puerta no funciona hasta completar el tutorial del dash
		# (el contador solo está en el texto del tutorial, aquí no hay otro número)
		if nivel_actual == 39 and tutorial_dash_activo:
			mostrar_mensaje(t("dash_first"), Color(1, 0.3, 0.3), 330)
			return
		# El slime gigante cierra la puerta mientras siga vivo
		if nivel_actual == nivel_jefe and jefe_vivo:
			mostrar_mensaje(t("kill_boss"), Color(1, 0.3, 0.3), 300)
			return
		# Carrera multijugador: la puerta de la meta te deja como espectador
		if mp.get("en_carrera", false):
			if mp.espectando:
				return
			if nivel_actual >= mp.meta:
				mp_termine.call_deferred()
				return
			mp_intento = 0
		# Dejar un slime enemigo vivo (niveles 36 a 39) también arruina el premio de las pistolas
		if nivel_actual >= nivel_armas and nivel_actual < nivel_jefe and get_tree().get_nodes_in_group("enemigos").size() > 0:
			run_limpia = false
		# La puerta del último nivel termina la Alpha
		if nivel_actual >= nivel_final:
			terminar_alpha.call_deferred()
			return
		# Terminar el nivel 15 sin perder corazones rojos: logro "Hitbox master" (solo una vez)
		var gana_hitbox = nivel_actual == nivel_lento_hasta and not dano_en_rojos and not logro_hitbox
		if gana_hitbox:
			logro_hitbox = true
			guardar_logros()
		# Terminar el nivel 25 sin perder corazones rojos (el dorado no cuenta): logro "Hitbox master II" (solo una vez)
		var gana_hitbox2 = nivel_actual == nivel_lento2_hasta and not dano_en_rojos2 and not logro_hitbox2
		if gana_hitbox2:
			logro_hitbox2 = true
			guardar_logros()
		nivel_actual += 1
		texto_nivel.text = t("level") + ": " + str(nivel_actual)
		# Con la mochila, cada 20 niveles (al acabar el 20, el 40...) ganas un sándwich
		var gana_sandwich = accesorio_activo == "mochila" and (nivel_actual - 1) % 20 == 0 and not mp.get("en_carrera", false)
		if gana_sandwich:
			sandwiches += 1
		# Diferido para no modificar la física dentro de la señal
		generar_mapa_procedural.call_deferred()
		if gana_sandwich:
			mostrar_mensaje.call_deferred(t("sandwich_got"), Color(1, 0.8, 0.4), 300)
		elif gana_hitbox:
			# Se muestra después de generar el nivel (que borra los carteles)
			mostrar_mensaje.call_deferred(t("ach_hitbox_msg"), Color(1, 0.84, 0), 280)
		elif gana_hitbox2:
			mostrar_mensaje.call_deferred(t("ach_hitbox2_msg"), Color(1, 0.84, 0), 250)


# ==========================================
# FINAL DE LA ALPHA Y LOGROS
# ==========================================
# Al abrir el juego se lee el archivo guardado en el dispositivo
# para saber qué logros ya se consiguieron antes.
# ==========================================
# DATOS EN LA NUBE (uno por nombre de usuario)
# ==========================================
# Los logros, mods y accesorios se guardan también en el servidor (el mismo de la multijugador).
# El primer dispositivo que usa un nombre se queda con él. Si otro dispositivo usa ese mismo nombre,
# el servidor lo rechaza y ese dispositivo guarda solo en su memoria.
const ARCHIVO_DISPOSITIVO = "user://dispositivo.cfg"
var nube_activa = false
var nube_ocupado = false
var nube_sucio = false
var nube_esperando = false
var nube_ts = 0              # fecha del último guardado local (para saber si la nube es más nueva)
var id_dispositivo = ""


func nube_url() -> String:
	if url_relay == "":
		return ""
	return url_relay.replace("wss://", "https://").replace("ws://", "http://")


# Número al azar que identifica este dispositivo (se crea una vez y no se sube a la nube)
func nube_id_dispositivo() -> String:
	if id_dispositivo != "":
		return id_dispositivo
	var cf = ConfigFile.new()
	if cf.load(ARCHIVO_DISPOSITIVO) == OK:
		id_dispositivo = str(cf.get_value("d", "id", ""))
	if id_dispositivo == "":
		id_dispositivo = Crypto.new().generate_random_bytes(12).hex_encode()
		cf.set_value("d", "id", id_dispositivo)
		cf.save(ARCHIVO_DISPOSITIVO)
	return id_dispositivo


# Devuelve {"codigo": código HTTP (0 = sin conexión), "datos": respuesta}
func nube_peticion(metodo: int, ruta: String, cuerpo: Dictionary = {}) -> Dictionary:
	var h = HTTPRequest.new()
	h.timeout = 90.0  # el servidor gratis tarda en despertar
	h.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(h)
	var texto_cuerpo = JSON.stringify(cuerpo) if metodo == HTTPClient.METHOD_POST else ""
	var err = h.request(nube_url() + ruta, ["Content-Type: application/json"], metodo, texto_cuerpo)
	if err != OK:
		h.queue_free()
		return {"codigo": 0, "datos": {}}
	var r = await h.request_completed
	h.queue_free()
	var json_texto = (r[3] as PackedByteArray).get_string_from_utf8()
	var js = JSON.parse_string(json_texto)
	return {"codigo": int(r[1]) if int(r[0]) == HTTPRequest.RESULT_SUCCESS else 0, "datos": js if js is Dictionary else {}}


func nube_aviso_ocupado():
	nube_activa = false
	mostrar_mensaje(t("nube_ocupada"), Color(1, 0.7, 0.3), 300)


# ---------- Contraseña de la cuenta ----------
signal nube_clave_lista(valor)
var nube_pidiendo = false
var nube_capa: CanvasLayer


func nube_clave_local(nombre: String) -> String:
	var cf = ConfigFile.new()
	if cf.load(ARCHIVO_DISPOSITIVO) == OK:
		return str(cf.get_value("c", nombre.to_upper(), ""))
	return ""


func nube_guardar_clave(nombre: String, clave: String):
	var cf = ConfigFile.new()
	cf.load(ARCHIVO_DISPOSITIVO)
	cf.set_value("c", nombre.to_upper(), clave)
	cf.save(ARCHIVO_DISPOSITIVO)


# Capa encima de todo con una caja vertical donde se ponen los textos y campos
func nube_abrir_capa() -> VBoxContainer:
	if is_instance_valid(nube_capa):
		nube_capa.queue_free()
	nube_capa = CanvasLayer.new()
	nube_capa.layer = 130
	nube_capa.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(nube_capa)
	var fondo = ColorRect.new()
	fondo.color = Color(0, 0, 0, 0.88)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	nube_capa.add_child(fondo)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centro = CenterContainer.new()
	nube_capa.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var caja = VBoxContainer.new()
	caja.add_theme_constant_override("separation", 14)
	caja.custom_minimum_size = Vector2(620, 0)
	centro.add_child(caja)
	return caja


func nube_cerrar_capa():
	if is_instance_valid(nube_capa):
		nube_capa.queue_free()
	nube_capa = null


func nube_etiqueta(caja: VBoxContainer, texto: String, tam: int, color: Color) -> Label:
	var l = Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tam)
	l.modulate = color
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(620, 0)
	caja.add_child(l)
	return l


func nube_espera():
	var caja = nube_abrir_capa()
	nube_etiqueta(caja, t("nube_conectando"), 32, Color(0.7, 0.85, 1))


# Cuadro de iniciar sesión ("login") o registrarse ("registro"). Devuelve {"u":..., "c":...} o {} si se cancela
func nube_dialogo(modo: String, error: String = "") -> Dictionary:
	var registro = modo == "registro"
	var caja = nube_abrir_capa()
	nube_etiqueta(caja, t("nube_t_registro") if registro else t("nube_t_login"), 40, Color(0, 0.6, 1))
	nube_etiqueta(caja, t("nube_s_registro") if registro else t("nube_s_login"), 20, Color(0.75, 0.75, 0.75))
	var campo_u = LineEdit.new()
	campo_u.placeholder_text = t("username")
	campo_u.max_length = 10
	campo_u.custom_minimum_size = Vector2(620, 56)
	campo_u.add_theme_font_size_override("font_size", 28)
	caja.add_child(campo_u)
	var campo1 = LineEdit.new()
	campo1.secret = true
	campo1.placeholder_text = t("nube_pw")
	campo1.max_length = 40
	campo1.custom_minimum_size = Vector2(620, 56)
	campo1.add_theme_font_size_override("font_size", 28)
	caja.add_child(campo1)
	var campo2: LineEdit = null
	if registro:
		campo2 = LineEdit.new()
		campo2.secret = true
		campo2.placeholder_text = t("nube_pw2")
		campo2.max_length = 40
		campo2.custom_minimum_size = Vector2(620, 56)
		campo2.add_theme_font_size_override("font_size", 28)
		caja.add_child(campo2)
	var aviso = nube_etiqueta(caja, error, 22, Color(1, 0.4, 0.4))
	var fila = HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 20)
	caja.add_child(fila)
	var enviar = func():
		var u = campo_u.text.strip_edges()
		if u == "":
			aviso.text = t("nube_sin_usuario")
		elif not registro and u.to_lower() == CLAVE_DUENO:
			nube_clave_lista.emit({"u": u, "c": ""})  # código del dueño: sin contraseña
		elif campo1.text.length() < 4:
			aviso.text = t("nube_corta")
		elif registro and campo2.text != campo1.text:
			aviso.text = t("nube_no_coincide")
		else:
			nube_clave_lista.emit({"u": u, "c": campo1.text})
	var boton_ok = crear_boton_en(fila, t("nube_aceptar"), 220, 56, 26)
	boton_ok.pressed.connect(enviar)
	var boton_no = crear_boton_en(fila, t("nube_cancelar"), 220, 56, 26)
	boton_no.pressed.connect(func(): nube_clave_lista.emit({}))
	campo_u.text_submitted.connect(func(_t): campo1.grab_focus())
	var tras_campo1 = func(_t):
		if registro:
			campo2.grab_focus()
		else:
			enviar.call()
	campo1.text_submitted.connect(tras_campo1)
	if campo2:
		campo2.text_submitted.connect(func(_t): enviar.call())
	campo_u.grab_focus.call_deferred()
	var r = await nube_clave_lista
	nube_cerrar_capa()
	return r if r is Dictionary else {}


# Usa los datos de la nube (si son más nuevos, o siempre al recuperar una cuenta)
func nube_aplicar(datos_texto: String, forzar: bool) -> bool:
	var cf = ConfigFile.new()
	if cf.parse(datos_texto) == OK and (forzar or int(cf.get_value("perfil", "ts", 0)) > nube_ts):
		cf.save(ARCHIVO_LOGROS)
		cargar_logros()
		if is_instance_valid(campo_nombre):
			campo_nombre.text = nombre_usuario
			actualizar_check()
			actualizar_boton_z()
		return true
	return false


# Deja la sesión iniciada con este usuario y esta contraseña
func nube_abrir_sesion(usuario: String, clave: String):
	nombre_usuario = usuario
	nombre_bloqueado = true
	nube_guardar_clave(usuario, clave)
	nube_activa = nube_url() != ""
	guardar_logros()
	mostrar_pantalla_principal()
	actualizar_boton_z()


# Iniciar sesión con usuario + contraseña. Devuelve "ok", "no", "demasiados" o "sin_conexion"
func nube_entrar_cuenta(usuario: String, clave: String, es_dueno: bool) -> String:
	if nube_pidiendo:
		return "sin_conexion"
	nube_pidiendo = true
	var res = "sin_conexion"
	if nube_url() != "":
		nube_espera()
		var r = await nube_peticion(HTTPClient.METHOD_POST, "/nube/entrar", {"nombre": usuario, "clave": clave, "dispositivo": nube_id_dispositivo()})
		nube_cerrar_capa()
		if r.codigo == 200:
			nube_aplicar(str(r.datos.get("datos", "")), true)  # los datos de la cuenta mandan
			nube_abrir_sesion(usuario, clave)
			mostrar_mensaje(t("nube_listo"), Color(0.4, 1, 0.4), 300)
			res = "ok"
		elif r.codigo == 404:
			res = "no"
			if es_dueno:
				# primera vez del dueño: se crea su cuenta con los datos de este dispositivo
				nombre_usuario = usuario
				nombre_bloqueado = true
				guardar_logros()
				var cf = ConfigFile.new()
				cf.load(ARCHIVO_LOGROS)
				var r2 = await nube_peticion(HTTPClient.METHOD_POST, "/nube/crear", {"nombre": usuario, "clave": clave, "dispositivo": nube_id_dispositivo(), "datos": cf.encode_to_text()})
				if r2.codigo == 200:
					nube_abrir_sesion(usuario, clave)
					res = "ok"
		elif r.codigo == 429:
			res = "demasiados"
	if es_dueno and res == "sin_conexion":
		nube_abrir_sesion(usuario, clave)  # sin internet el dueño entra igual (solo en este dispositivo)
		res = "ok"
	nube_pidiendo = false
	return res


func _on_login_pulsado():
	var error = ""
	for intento in range(8):
		var d = await nube_dialogo("login", error)
		if d.is_empty():
			return
		var u = str(d["u"]).strip_edges().left(10)
		var r
		if u.to_lower() == CLAVE_DUENO:
			# Código del dueño: si en este dispositivo ya entraste con tu contraseña, usa esa misma cuenta
			var guardada = nube_clave_local(NOMBRE_DUENO)
			r = await nube_entrar_cuenta(NOMBRE_DUENO, guardada if guardada != "" else CLAVE_DUENO, true)
		elif u.to_upper() == NOMBRE_DUENO:
			# El nombre del dueño solo entra con la contraseña del dueño
			if str(d["c"]).sha256_text() == HUELLA_DUENO:
				r = await nube_entrar_cuenta(NOMBRE_DUENO, str(d["c"]), true)
			else:
				error = t("nube_mala_login")
				continue
		else:
			r = await nube_entrar_cuenta(u, str(d["c"]), false)
		if r == "ok":
			return
		if r == "sin_conexion":
			mostrar_mensaje(t("nube_sin_conexion"), Color(1, 0.7, 0.3), 300)
			return
		error = t("nube_demasiados") if r == "demasiados" else t("nube_mala_login")


func _on_registro_pulsado():
	var error = ""
	for intento in range(8):
		var d = await nube_dialogo("registro", error)
		if d.is_empty():
			return
		var u = str(d["u"]).strip_edges().left(10)
		var c = str(d["c"])
		if u.to_upper() == NOMBRE_DUENO or u.to_lower() == CLAVE_DUENO:
			error = t("nube_reservado")
			continue
		if nube_url() == "":
			mostrar_mensaje(t("nube_sin_conexion"), Color(1, 0.7, 0.3), 300)
			return
		# los datos de este dispositivo pasan a ser los de la cuenta nueva
		var antes_nombre = nombre_usuario
		var antes_bloq = nombre_bloqueado
		nombre_usuario = u
		nombre_bloqueado = true
		guardar_logros()
		var cf = ConfigFile.new()
		cf.load(ARCHIVO_LOGROS)
		nube_espera()
		var r = await nube_peticion(HTTPClient.METHOD_POST, "/nube/crear", {"nombre": u, "clave": c, "dispositivo": nube_id_dispositivo(), "datos": cf.encode_to_text()})
		nube_cerrar_capa()
		if r.codigo == 200:
			nube_abrir_sesion(u, c)
			mostrar_mensaje(t("nube_listo"), Color(0.4, 1, 0.4), 300)
			return
		nombre_usuario = antes_nombre
		nombre_bloqueado = antes_bloq
		guardar_logros()
		if r.codigo == 409:
			error = t("nube_existe")
		elif r.codigo == 429:
			error = t("nube_demasiados")
		else:
			mostrar_mensaje(t("nube_sin_conexion"), Color(1, 0.7, 0.3), 300)
			return


# Cerrar sesión: sube lo último, borra lo de este dispositivo y reinicia el juego limpio
func _on_cerrar_sesion_pulsado():
	if nube_activa and not nube_ocupado:
		await nube_subir_ahora()
	nube_guardar_clave(nombre_usuario, "")
	cerrando_sesion = true
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ARCHIVO_LOGROS))
	get_tree().reload_current_scene()


# Al darle a Jugar: con sesión iniciada, sincroniza con la nube usando la contraseña guardada
func nube_sincronizar():
	nube_activa = false
	if nombre_usuario == "" or not nombre_bloqueado or nube_url() == "" or nube_ocupado or nube_pidiendo:
		return
	var clave = nube_clave_local(nombre_usuario)
	if clave == "":
		return  # sin contraseña guardada: solo en este dispositivo
	nube_ocupado = true
	var r = await nube_peticion(HTTPClient.METHOD_POST, "/nube/entrar", {"nombre": nombre_usuario, "clave": clave, "dispositivo": nube_id_dispositivo()})
	nube_ocupado = false
	if r.codigo == 200:
		nube_activa = true
		if not nube_aplicar(str(r.datos.get("datos", "")), false):
			nube_subir_ahora()
	elif r.codigo == 404:
		# el registro desapareció del servidor: se vuelve a crear con lo de aquí
		var cf = ConfigFile.new()
		cf.load(ARCHIVO_LOGROS)
		var r2 = await nube_peticion(HTTPClient.METHOD_POST, "/nube/crear", {"nombre": nombre_usuario, "clave": clave, "dispositivo": nube_id_dispositivo(), "datos": cf.encode_to_text()})
		nube_activa = r2.codigo == 200


# Cada guardado local pide subirlo; se junta todo lo de 3 s en una sola subida
func nube_subir_pronto():
	if not nube_activa:
		return
	nube_sucio = true
	if nube_esperando:
		return
	nube_esperando = true
	await get_tree().create_timer(3.0, true).timeout
	nube_esperando = false
	nube_subir_ahora()


func nube_subir_ahora():
	if not nube_activa or nube_ocupado or nombre_usuario == "":
		return
	var cf = ConfigFile.new()
	if cf.load(ARCHIVO_LOGROS) != OK:
		return
	nube_sucio = false
	nube_ocupado = true
	var r = await nube_peticion(HTTPClient.METHOD_POST, "/nube", {"nombre": nombre_usuario, "clave": nube_clave_local(nombre_usuario), "dispositivo": nube_id_dispositivo(), "datos": cf.encode_to_text()})
	nube_ocupado = false
	if r.codigo == 409:
		nube_aviso_ocupado()
	elif r.codigo == 401:
		nube_activa = false  # contraseña distinta: se guarda solo aquí hasta volver a entrar
	elif nube_sucio:
		nube_subir_pronto()


func cargar_logros():
	var archivo = ConfigFile.new()
	if archivo.load(ARCHIVO_LOGROS) == OK:
		logro_end = archivo.get_value("logros", "end", false)
		logro_gold = archivo.get_value("logros", "gold", false)
		logro_modder = archivo.get_value("logros", "modder", false)
		logro_hitbox = archivo.get_value("logros", "hitbox", false)
		logro_hitbox2 = archivo.get_value("logros", "hitbox2", false)
		logro_door = archivo.get_value("logros", "door", false)
		logro_slimekiller = archivo.get_value("logros", "slimekiller", false)
		kkk_desbloqueado = archivo.get_value("logros", "kkk", false)
		logro_mochila = archivo.get_value("logros", "mochila", false)
		partidas_para_roja = int(archivo.get_value("logros", "roja_cuenta", randi_range(1, 10)))
		logro_piedras = archivo.get_value("logros", "piedras_logro", false)
		logro_minero = archivo.get_value("logros", "minero", false)
		logro_pistolas = archivo.get_value("logros", "pistolas", false)
		logro_sticky = archivo.get_value("logros", "sticky", false)
		piedras_rotas = int(archivo.get_value("logros", "piedras", 0))
		tutorial_dash_completo = archivo.get_value("logros", "tutorial_dash", false)
		nube_ts = int(archivo.get_value("perfil", "ts", 0))
		nombre_bloqueado = archivo.get_value("perfil", "bloqueado", false)
		nombre_usuario = str(archivo.get_value("perfil", "nombre", "")).left(10)
		idioma = str(archivo.get_value("perfil", "idioma", idioma))
		if not IDIOMAS.has(idioma):
			idioma = "en"
		mods_instalados = archivo.get_value("mods", "instalados", ["base"])
		mod_activo = archivo.get_value("mods", "activo", "base")
		accesorio_activo = archivo.get_value("mods", "accesorio", "")
		# Migración: en la 3.9.0 el pico era un mod; ahora es un accesorio
		if mod_activo == "minero":
			mod_activo = "base"
			accesorio_activo = "minero"
		mods_instalados.erase("minero")
		# Seguridad: el mod activo siempre debe estar instalado
		if not mods_instalados.has("base"):
			mods_instalados.append("base")
		if not mods_instalados.has(mod_activo):
			mod_activo = "base"
		# Un mod bloqueado no puede estar instalado ni activo (ILS exige matar al slime gigante)
		if not mod_desbloqueado("ils"):
			mods_instalados.erase("ils")
			if mod_activo == "ils":
				mod_activo = "base"
		if not mod_desbloqueado("kkk"):
			mods_instalados.erase("kkk")
			if mod_activo == "kkk":
				mod_activo = "base"
		if accesorio_activo != "" and not accesorio_desbloqueado(accesorio_activo):
			accesorio_activo = ""


func guardar_logros():
	if cerrando_sesion:
		return
	var archivo = ConfigFile.new()
	archivo.set_value("logros", "end", logro_end)
	archivo.set_value("logros", "gold", logro_gold)
	archivo.set_value("logros", "modder", logro_modder)
	archivo.set_value("logros", "hitbox", logro_hitbox)
	archivo.set_value("logros", "hitbox2", logro_hitbox2)
	archivo.set_value("logros", "door", logro_door)
	archivo.set_value("logros", "slimekiller", logro_slimekiller)
	archivo.set_value("logros", "kkk", kkk_desbloqueado)
	archivo.set_value("logros", "mochila", logro_mochila)
	archivo.set_value("logros", "roja_cuenta", partidas_para_roja)
	archivo.set_value("logros", "piedras_logro", logro_piedras)
	archivo.set_value("logros", "minero", logro_minero)
	archivo.set_value("logros", "pistolas", logro_pistolas)
	archivo.set_value("logros", "sticky", logro_sticky)
	archivo.set_value("logros", "piedras", piedras_rotas)
	archivo.set_value("logros", "tutorial_dash", tutorial_dash_completo)
	archivo.set_value("perfil", "bloqueado", nombre_bloqueado)
	archivo.set_value("perfil", "nombre", nombre_usuario)
	archivo.set_value("perfil", "idioma", idioma)
	nube_ts = int(Time.get_unix_time_from_system())
	archivo.set_value("perfil", "ts", nube_ts)
	archivo.set_value("mods", "instalados", mods_instalados)
	archivo.set_value("mods", "accesorio", accesorio_activo)
	archivo.set_value("mods", "activo", mod_activo)
	archivo.save(ARCHIVO_LOGROS)
	nube_subir_pronto()


# Pantalla final: "You finished the Alpha!" + logro ¿End? (el texto del logro solo sale la primera vez)
func terminar_alpha():
	var primera_vez = not logro_end
	logro_end = true
	var gana_pistolas = run_limpia and not logro_pistolas
	if gana_pistolas:
		logro_pistolas = true
	run_limpia = true  # la próxima partida empieza limpia
	guardar_logros()

	# La Alpha terminó: ya no hay partida que guardar (se borra el archivo de guardado)
	partida_en_curso = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ARCHIVO_PARTIDA))

	get_tree().paused = true

	var capa_fin = CanvasLayer.new()
	capa_fin.layer = 100
	capa_fin.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(capa_fin)

	var fondo = ColorRect.new()
	fondo.color = Color(0, 0, 0, 1)
	capa_fin.add_child(fondo)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var centro = CenterContainer.new()
	capa_fin.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var caja = VBoxContainer.new()
	caja.alignment = BoxContainer.ALIGNMENT_CENTER
	caja.add_theme_constant_override("separation", 20)
	centro.add_child(caja)

	var puerta_deco = ColorRect.new()
	puerta_deco.color = Color(0, 0.6, 1)
	puerta_deco.custom_minimum_size = Vector2(60, 100)
	puerta_deco.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	caja.add_child(puerta_deco)

	var titulo = Label.new()
	titulo.text = t("end_title")
	titulo.add_theme_font_size_override("font_size", 64)
	titulo.modulate = Color(0, 0.6, 1)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(titulo)

	# El logro solo se muestra la primera vez; después queda solo el título y el botón MENU
	if primera_vez:
		var aviso = Label.new()
		aviso.text = t("ach_unlocked")
		aviso.add_theme_font_size_override("font_size", 26)
		aviso.modulate = Color(0.6, 0.6, 0.6)
		aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caja.add_child(aviso)

		var nombre_logro = Label.new()
		nombre_logro.text = t("ach_end_n")
		nombre_logro.add_theme_font_size_override("font_size", 52)
		nombre_logro.modulate = Color(1, 0.84, 0)
		nombre_logro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caja.add_child(nombre_logro)

	if gana_pistolas:
		var premio = Label.new()
		premio.text = t("pistolas_ganadas")
		premio.add_theme_font_size_override("font_size", 40)
		premio.modulate = Color(0.4, 1, 0.4)
		premio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caja.add_child(premio)

	var boton_menu = Button.new()
	boton_menu.text = t("menu")
	boton_menu.custom_minimum_size = Vector2(280, 80)
	boton_menu.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	boton_menu.add_theme_font_size_override("font_size", 40)
	boton_menu.pressed.connect(_volver_al_menu)
	caja.add_child(boton_menu)
	boton_menu.grab_focus.call_deferred()


# Reinicia el juego desde el menú principal
func _volver_al_menu():
	get_tree().paused = false
	get_tree().reload_current_scene()


# ==========================================
# LÍMITES PERIMETRALES DE LA PANTALLA
# ==========================================
func _enter_tree():
	var ancho = 18 * 64
	var alto = 10 * 64
	crear_barrera_invisible(Vector2(ancho / 2, 0), Vector2(ancho, 10))
	crear_barrera_invisible(Vector2(ancho / 2, alto), Vector2(ancho, 10))
	crear_barrera_invisible(Vector2(0, alto / 2), Vector2(10, alto))
	crear_barrera_invisible(Vector2(ancho, alto / 2), Vector2(10, alto))


func crear_barrera_invisible(pos, tam):
	var b = StaticBody2D.new()
	var c = CollisionShape2D.new()
	var f = RectangleShape2D.new()
	f.size = tam
	c.shape = f
	b.add_child(c)
	b.position = pos
	add_child(b)


# ==========================================
# CREACIÓN Y MOVIMIENTO DEL JUGADOR
# ==========================================
# Imagen del personaje: si en el proyecto existe "personaje.png" se usa esa; si no, el ícono de Godot.
# Se dibuja siempre de unos 51 px de ancho, sea del tamaño que sea la imagen.
func textura_personaje() -> Texture2D:
	if ResourceLoader.exists("res://personaje.png"):
		return load("res://personaje.png")
	return preload("res://icon.svg")


func escala_personaje() -> Vector2:
	var tex = textura_personaje()
	var ancho = maxf(float(tex.get_width()), 1.0)
	return Vector2.ONE * (51.2 / ancho)


func crear_jugador_auxiliar():
	jugador = CharacterBody2D.new()
	var sprite = Sprite2D.new()
	sprite.texture = textura_personaje()
	sprite.scale = escala_personaje()

	var colision = CollisionShape2D.new()
	var forma = RectangleShape2D.new()
	forma.size = Vector2(50, 50)
	colision.shape = forma

	# Luz que acompaña al jugador en los niveles oscuros
	luz_jugador = PointLight2D.new()
	luz_jugador.texture = crear_textura_luz()
	luz_jugador.texture_scale = 0.35
	luz_jugador.energy = 1.3
	luz_jugador.enabled = false

	sprite_jugador = sprite
	jugador.add_child(sprite)
	jugador.add_child(colision)
	jugador.add_child(luz_jugador)
	jugador.position = Vector2(96, 5 * 64 + 32)
	crear_arma()  # la pistola (solo se ve desde el nivel 36)

	var script_jugador = GDScript.new()
	script_jugador.source_code = """
extends CharacterBody2D

var velocidad = 300.0
var impulso = Vector2.ZERO
var tiempo_impulso = 0.0

func _physics_process(delta):
	# Disparo del slime: durante unos instantes el personaje sale volando
	if tiempo_impulso > 0.0:
		tiempo_impulso -= delta
		velocity = impulso
		move_and_slide()
		return

	var dir = Vector2.ZERO
	if Input.is_action_pressed("ui_right"):
		dir.x += 1
	if Input.is_action_pressed("ui_left"):
		dir.x -= 1
	if Input.is_action_pressed("ui_down"):
		dir.y += 1
	if Input.is_action_pressed("ui_up"):
		dir.y -= 1

	velocity = dir.normalized() * velocidad
	move_and_slide()
"""
	script_jugador.reload()
	jugador.set_script(script_jugador)
	jugador.set("velocidad", velocidad_jugador)
	add_child(jugador)
