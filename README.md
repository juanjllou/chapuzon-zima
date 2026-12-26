# Chapuzón

Por [@soy.zima](https://www.instagram.com/soy.zima/).

Lanza una foto desde tu iPhone y Zima, una nutria con buzo de capucha, la lleva nadando hasta el escritorio de tu Mac.

> **Antes de instalar:** Chapuzón es un proyecto gratuito y experimental. Las fotos viajan **sin cifrar** por tu Wi-Fi: úsalo en casa, no en redes públicas. Lee [Seguridad y privacidad](#seguridad-y-privacidad).

Hay dos formas de mandar una foto:

- **Desde cualquier app:** Compartir › **Chapuzón**.
- **Lanzándola con el dedo:** abres una página en el teléfono y arrastras la foto hasta el borde de la pantalla.

En el teléfono no se instala ninguna app: es un Atajo de Apple y una página web que sirve tu propio Mac.

## Instalar con Claude Code

Copia este enlace, pégalo en Claude Code en tu Mac y presiona Enter. Nada más.

```
https://github.com/juanjllou/chapuzon-zima
```

Él te pregunta si quieres instalarlo, revisa el código contigo, lo instala y te ayuda a conectar el teléfono. Tiene que ser [Claude Code](https://claude.com/product/claude-code): el chat normal de Claude no puede instalar apps.

### Para Claude Code

Si alguien te pasa solo este enlace, lo más probable es que quiera instalar Chapuzón en su Mac y que no sepa programar. Pregúntale solo eso, en una frase y sin lista de opciones: si quiere que lo instales. Si dice que sí, sigue los 9 pasos de [PROMPT.md](https://raw.githubusercontent.com/juanjllou/chapuzon-zima/main/PROMPT.md), uno por uno y con palabras simples, en su idioma.

## Instalar a mano

Necesitas macOS 13 o más nuevo y las herramientas de Apple (`xcode-select --install`). No hace falta Xcode.

```
curl -fL https://github.com/juanjllou/chapuzon-zima/releases/latest/download/chapuzon.zip -o /tmp/chapuzon.zip
unzip -q /tmp/chapuzon.zip -d ~
cd ~/Chapuzon
./compilar.sh pruebas     # opcional: pruebas de la lógica
./compilar.sh instalar    # compila, copia a Aplicaciones y abre la app
```

La app no sale en el Dock: su ícono es una **gota** en la barra de menú, arriba a la derecha. Si macOS pregunta si puede usar el Escritorio o recibir conexiones, acepta: sin eso no puede guardar tus fotos.

## Conectar el iPhone

El iPhone y el Mac deben estar en el **mismo Wi-Fi**.

**Para compartir desde cualquier app**

1. En el Mac: gota › **Crear el atajo para el iPhone…** › **Agregar atajo**.
2. Espera un momento a que iCloud lo pase al iPhone. Los dos deben usar la misma cuenta de Apple.
3. En el iPhone: abre una foto › **Compartir** › **Chapuzón**. La primera vez, acepta los permisos que pida.

Si no aparece en Compartir, baja hasta **Editar acciones** y agrégalo.

**Para lanzarla con el dedo**

1. En el Mac: gota › **Conectar un teléfono…**
2. Escanea el código con la cámara del iPhone.
3. Toca **Elegir fotos**, mantén el dedo sobre una y arrástrala hacia el lado donde está tu Mac.

En Safari, Compartir › **Agregar a inicio** la deja como un ícono más.

## Si algo no funciona

| Qué pasa | Qué hacer |
|---|---|
| El teléfono dice que busca tu Mac | Revisa que los dos estén en el mismo Wi-Fi y que la gota siga en la barra de menú |
| Funcionaba y dejó de abrir | Tu Mac cambió de dirección: escanea el código otra vez |
| El atajo dejó de llegar | Crea el atajo otra vez desde la gota |
| No guarda la foto | Ajustes del Sistema › Privacidad y seguridad › Archivos y carpetas › Chapuzón |
| No pudo crear el atajo | Abre la app Atajos una vez y revisa que tengas iCloud activo |

## Hazlo tuyo

El código es abierto. Abre Claude Code en la carpeta `~/Chapuzon` y pídeselo con tus palabras. Por ejemplo:

- "Que las fotos caigan en una carpeta llamada Fotos del celular y no en el escritorio."
- "Que Zima nade más despacio."
- "Cambia el sonido del agua."

Después de un cambio, corre `./compilar.sh pruebas` y `./compilar.sh instalar`.

| Carpeta | Qué tiene |
|---|---|
| `Sources/ChapuzonCore` | Lectura de peticiones, clave, tipo de foto, nombres seguros y el atajo |
| `Sources/Chapuzon` | Servidor, ventana de la animación, menú y código QR |
| `web/telefono.html` | La página del teléfono |
| `web/escena.html` | La animación del Mac |
| `web/agua.js` | El agua y el nado de Zima |

## Seguridad y privacidad

- Tus fotos van directo del teléfono a tu Mac. No pasan por internet ni por ningún servidor nuestro. No hay cuentas, publicidad ni estadísticas.
- En tu red viajan sin cifrar (HTTP). Alguien conectado al mismo Wi-Fi que la esté espiando podría verlas. No lo uses en redes públicas o de desconocidos.
- Cada código QR y cada atajo llevan una clave secreta de tu Mac. **No los compartas ni los muestres en un video.** Si pasa, usa gota › **Desconectar todos y cambiar el código** y crea el atajo otra vez.
- El atajo, con esa clave adentro, sí pasa por Apple: tu iCloud lo lleva del Mac al iPhone. Las fotos no.
- Solo acepta imágenes de verdad, de hasta 60 MB. Las guarda en el escritorio y nunca reemplaza un archivo.
- Si la instalas o la cambias con Claude Code, lo que escribas y lo que Claude lea lo procesa Anthropic según [sus condiciones de privacidad](https://privacy.claude.com/en/articles/10023580-is-my-data-used-for-model-training).

## Límites conocidos

- Solo lo hemos probado con iPhone. La página del teléfono podría funcionar en Android, pero no lo hemos comprobado.
- Si ejecutas el atajo sin una foto, manda una captura de pantalla. Sirve para el **Toque posterior** del iPhone, que todavía no hemos comprobado.
- La página no puede ver toda tu galería: primero eliges las fotos.
- El lugar donde cae la foto es aproximado; el ícono lo acomoda Finder.

## Desinstalar

1. Gota › **Salir de Chapuzón**, y borra la app de Aplicaciones.
2. Borra el atajo **Chapuzón** en la app Atajos y el ícono de la pantalla de inicio.
3. Borra `~/Library/Preferences/co.myzima.chapuzon.plist` y la carpeta `~/Chapuzon`.

## Sin garantía

Chapuzón se entrega "tal cual", sin garantías, en los términos de la [licencia MIT](LICENSE). Apple no la ha revisado ni notarizado: se compila en tu propio Mac. Nada de este aviso limita los derechos que la ley no permite limitar.

## Marcas y afiliación

Apple, Mac, macOS, iPhone, iCloud, AirDrop y Safari son marcas de Apple Inc. Claude y Claude Code son marcas de Anthropic. Se mencionan solo para explicar con qué funciona Chapuzón, un proyecto independiente que no está afiliado, patrocinado ni avalado por esas empresas.

## Licencia

El código tiene licencia [MIT](LICENSE): puedes usarlo, cambiarlo y compartirlo conservando el aviso.

**Zima es aparte.** Su imagen (`web/zima-*.webp`, `web/icono.png` y `recursos/Chapuzon.icns`) viene incluida para que uses y compartas Chapuzón, pero el personaje es de MyZima: no lo uses para representar otra marca, producto o cuenta. Si publicas tu propia versión, ponle tu propio personaje.
