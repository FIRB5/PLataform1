const escenario = document.querySelector('.escenario');
const cuarto = escenario.querySelector('.cuarto');
const portada = escenario.querySelector('.portada');
const carga = escenario.querySelector('.carga');
const medidor = escenario.querySelector('.medidor');
const mensaje = carga.querySelector('p');
const barra = escenario.querySelector('.barra');
const jugar = escenario.querySelector('.jugar');
const braseros = [...escenario.querySelectorAll('.brasero')];
const quieto = matchMedia('(prefers-reduced-motion: reduce)');
const tactil = escenario.querySelector('.tactil');
const cruz = escenario.querySelector('.cruz');
const dedo = matchMedia('(pointer: coarse)');
let marco = null;

function prender() {
	braseros.forEach((brasero, i) => {
		if (quieto.matches) return brasero.classList.add('arde');
		setTimeout(() => brasero.classList.add('prende'), i * 180);
	});
}

function apagar() {
	braseros.forEach((brasero) => brasero.classList.remove('prende', 'arde'));
}

braseros.forEach((brasero) => brasero.addEventListener('animationend', () => {
	brasero.classList.replace('prende', 'arde');
}));

// La antorcha del juego sirve de barra: la fila 8 son brasas y la 0, la llama completa
function avanzar(parte) {
	medidor.style.setProperty('--fila', Math.round((1 - parte) * 8));
	mensaje.textContent = `Cargando ${Math.round(parte * 100)} %`;
}

// Sin esto, las teclas mueven la pagina y no al mago
function darFoco() {
	marco.focus({ preventScroll: true });
	marco.contentDocument.getElementById('canvas').focus({ preventScroll: true });
}

function empezar() {
	escenario.dataset.estado = 'cargando';
	portada.hidden = true;
	carga.hidden = false;
	avanzar(0);
	prender();
	if (dedo.matches) ocuparPantalla();
	marco = document.createElement('iframe');
	marco.title = 'The Game';
	marco.allow = 'autoplay; fullscreen; gamepad';
	marco.src = 'juego/index.html';
	cuarto.prepend(marco);
}

// Vuelve a la portada. Con un texto, dice ahi que paso
function terminar(aviso = '') {
	soltarTodo();
	dejarPantalla();
	marco?.remove();
	marco = null;
	escenario.dataset.estado = 'apagado';
	carga.hidden = true;
	barra.hidden = true;
	portada.hidden = false;
	if (aviso) portada.querySelector('.nota').textContent = aviso;
	apagar();
	jugar.focus({ preventScroll: true });
}

const respuestas = {
	progreso: avanzar,
	listo() {
		escenario.dataset.estado = 'jugando';
		carga.hidden = true;
		barra.hidden = false;
		darFoco();
	},
	salio: () => terminar(),
	error: () => terminar('El juego no cargó. Revisa tu conexión y dale otra vez a Jugar.'),
	'sin-soporte': () => terminar('Este navegador no puede abrir el juego. Actualízalo o prueba con otro.'),
};

addEventListener('message', (evento) => {
	if (!marco || evento.origin !== location.origin || evento.source !== marco.contentWindow) return;
	respuestas[evento.data?.juego]?.(evento.data.valor);
});

jugar.addEventListener('click', empezar);
// En iPhone no existe la pantalla completa para un juego
const completa = escenario.querySelector('.completa');
completa.hidden = !document.fullscreenEnabled;
completa.addEventListener('click', () => {
	marco.requestFullscreen().catch(console.error);
	darFoco();
});

// ---------- Botones para el celular ----------
// Cada boton presiona la misma tecla que en la computadora, asi que el juego no nota la diferencia

const NOMBRES = { KeyW: 'w', KeyE: 'e', KeyQ: 'q', KeyF: 'f', KeyY: 'y', Space: ' ', ShiftLeft: 'Shift' };
const dedos = new Map(); // Las teclas que sostiene cada dedo
let apretadas = new Set();

function ocuparPantalla() {
	escenario.classList.add('en-mano');
	document.documentElement.classList.add('con-dedos');
	tactil.hidden = false;
	// Donde se puede (Android), ademas quita la barra del navegador y acuesta la pantalla
	if (document.fullscreenEnabled) {
		escenario.requestFullscreen({ navigationUI: 'hide' })
			.then(() => screen.orientation.lock('landscape'))
			.catch(() => {});
	}
}

function dejarPantalla() {
	escenario.classList.remove('en-mano');
	document.documentElement.classList.remove('con-dedos');
	tactil.hidden = true;
	if (document.fullscreenElement) document.exitFullscreen().catch(() => {});
}

function mandar(tipo, tecla) {
	const ventana = marco?.contentWindow;
	ventana?.document.getElementById('canvas')?.dispatchEvent(new ventana.KeyboardEvent(tipo, {
		code: tecla, key: NOMBRES[tecla] ?? tecla, bubbles: true, cancelable: true,
	}));
}

function actualizar() {
	const ahora = new Set([...dedos.values()].flat());
	for (const tecla of apretadas) if (!ahora.has(tecla)) mandar('keyup', tecla);
	for (const tecla of ahora) if (!apretadas.has(tecla)) mandar('keydown', tecla);
	apretadas = ahora;
	for (const boton of tactil.querySelectorAll('[data-tecla]')) {
		boton.classList.toggle('apretado', ahora.has(boton.dataset.tecla));
	}
}

function soltarTodo() {
	dedos.clear();
	actualizar();
}

// Hacia los lados hay mas espacio que hacia arriba y abajo, para no entrar a una puerta al caminar
function direcciones(evento) {
	const caja = cruz.getBoundingClientRect();
	const x = (evento.clientX - caja.left) / caja.width - .5;
	const y = (evento.clientY - caja.top) / caja.height - .5;
	if (Math.hypot(x, y) < .1) return [];
	const teclas = [];
	if (Math.abs(x) > Math.abs(y) * .5) teclas.push(x < 0 ? 'ArrowLeft' : 'ArrowRight');
	if (Math.abs(y) > Math.abs(x) * .7) teclas.push(y < 0 ? 'ArrowUp' : 'ArrowDown');
	return teclas;
}

function teclasDe(evento) {
	if (evento.target.closest('.cruz')) return direcciones(evento);
	const boton = evento.target.closest('[data-tecla]');
	return boton && [boton.dataset.tecla];
}

tactil.addEventListener('pointerdown', (evento) => {
	const teclas = teclasDe(evento);
	if (!teclas) return;
	evento.target.setPointerCapture(evento.pointerId);
	dedos.set(evento.pointerId, teclas);
	actualizar();
});
cruz.addEventListener('pointermove', (evento) => {
	if (!dedos.has(evento.pointerId)) return;
	dedos.set(evento.pointerId, direcciones(evento));
	actualizar();
});
for (const fin of ['pointerup', 'pointercancel', 'lostpointercapture']) {
	tactil.addEventListener(fin, (evento) => {
		if (dedos.delete(evento.pointerId)) actualizar();
	});
}
// Si el boton se queda con el foco, el juego cree que te fuiste y suelta las teclas
for (const inicio of ['touchstart', 'mousedown']) {
	tactil.addEventListener(inicio, (evento) => {
		if (evento.target.closest('.cruz, [data-tecla]')) evento.preventDefault();
	}, { passive: false });
}
tactil.addEventListener('contextmenu', (evento) => evento.preventDefault());
tactil.querySelector('.cerrar').addEventListener('click', () => terminar());
document.addEventListener('visibilitychange', soltarTodo);

// Los personajes solo se mueven mientras se ven
const vigia = new IntersectionObserver((salas) => {
	for (const sala of salas) sala.target.classList.toggle('a-la-vista', sala.isIntersecting);
});
document.querySelectorAll('.niveles .sala').forEach((sala) => vigia.observe(sala));
