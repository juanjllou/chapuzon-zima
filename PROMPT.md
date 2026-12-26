# Prompt para Claude Code

Lo más fácil es pegar solo el enlace `https://github.com/juanjllou/chapuzon-zima` en Claude Code. Estos son los pasos que él sigue; si prefieres, copia todo lo que está dentro del recuadro y pégalo tú.

```
Quiero instalar Chapuzón en mi Mac: una app gratis y de código abierto que recibe fotos de mi iPhone por el Wi-Fi de mi casa, mientras una nutria las trae nadando. El código está en https://github.com/juanjllou/chapuzon-zima

Hazlo paso a paso y explícame todo en palabras simples, porque no soy programador:

1. Revisa que tenga macOS 13 o más nuevo y las herramientas de Apple (xcode-select -p). Si faltan, corre xcode-select --install y espera a que yo termine de instalarlas.
2. Descarga el código de https://github.com/juanjllou/chapuzon-zima/releases/latest/download/chapuzon.zip y descomprímelo en mi carpeta de usuario: queda en ~/Chapuzon. Si esa carpeta ya existe, pregúntame antes de tocarla.
3. Antes de compilar, lee el código y dime en pocas líneas qué hace, qué guarda, quién puede mandarle fotos a mi Mac y si manda algo a internet. Si ves algo raro, detente y dime.
4. Corre ./compilar.sh pruebas. Si algo falla, no sigas: muéstrame el error.
5. Corre ./compilar.sh instalar. Si ya tenía Chapuzón, avísame antes: reemplaza la versión anterior.
6. Guíame con lo que pregunte macOS, como usar el Escritorio o recibir conexiones. Eso lo acepto yo. La app no sale en el Dock: es una gota en la barra de menú, arriba a la derecha.
7. Ayúdame a conectar el iPhone, que debe estar en el mismo Wi-Fi. En la gota: "Crear el atajo para el iPhone…" y luego "Agregar atajo". Después, en el iPhone: abro una foto, Compartir, Chapuzón, y acepto lo que pida.
8. Pídeme que mande una foto de prueba y confirma conmigo que llegó. Si no llega, usa la tabla "Si algo no funciona" del README.
9. Pregúntame si quiero cambiar algo, por ejemplo la carpeta donde caen las fotos, el sonido o la velocidad de Zima. Si digo que sí, cambia el código, corre las pruebas y vuelve a instalar. No quites la revisión de la clave ni la de que el archivo sea una imagen.

El código QR y el atajo llevan una clave secreta de mi Mac: no la escribas en el chat y recuérdame no mostrarla. No uses sudo ni cambies ningún otro ajuste de mi Mac.
```
