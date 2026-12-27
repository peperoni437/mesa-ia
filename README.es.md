# Mesa IA

[English](README.md) · [API Swift y JSON](docs/layout.md) · [Cómo contribuir](CONTRIBUTING.md) · [Licencia MIT](LICENSE)

Organiza varias ventanas del Mac con un atajo. Puedes dar a tu editor el doble de espacio que al terminal, comparar tres asistentes de IA o distribuir varias ventanas de navegador en una pantalla vertical.

**[Prueba el planificador en el navegador](https://peperoni437.github.io/mesa-ia/)** sin instalar nada. Elige **Escritorio** y cambia **Ancho** a `1641`. Falta un punto para que quepan las tres ventanas. Con `1642` encajan justo. Pulsa **Descargar JSON** para comprobar el mismo reparto con Swift.

**¿Qué pasa si una aplicación no admite el ancho que le toca?** Mesa IA mide la ventana, reserva su tamaño mínimo y vuelve a repartir el espacio restante. Si las ventanas se solapan o se desconecta la pantalla, intenta recuperar la disposición anterior.

![La primera columna necesita 520 puntos. Las otras dos reciben 885 y 443 puntos.](docs/desk.svg)

La vista previa se genera a partir de [desk.json](Examples/desk.json). La app, el programa de terminal y la biblioteca [MesaLayout](Sources/MesaLayout) usan el mismo motor Swift. Funciona sin cuentas, claves de IA ni dependencias de terceros.

Los ejemplos en JSON usan algunas medidas y separaciones que el menú no ofrece. Para probar tus propios ajustes, elige **Exportar disposición** en la app para Mac y carga el archivo en la sección **Abre una disposición** del navegador. El planificador calcula las medidas localmente sin mover las ventanas.

## Comprueba el reparto con Swift

Necesitas Swift 6. En macOS bastan las [herramientas de línea de comandos de Apple](https://developer.apple.com/xcode/resources/). Desde la carpeta del proyecto, ejecuta

```sh
bash Scripts/test.sh
.build/mesa/mesa-plan Examples/desk.json
.build/mesa/mesa-plan --svg Examples/portrait.json > vertical.svg
```

Para comparar el resultado con el del navegador, guarda la descarga como `mesa-layout.json` en la carpeta del proyecto y ejecuta `.build/mesa/mesa-plan mesa-layout.json`. Con un ancho de 1642 puntos, las ventanas deben medir `520`, `660` y `390` puntos.

Usa `bash` como en los ejemplos. Así los scripts funcionan aunque hayan perdido el permiso de ejecución al subirlos por la web. Las pruebas usan ventanas simuladas. Abre `vertical.svg` en un navegador para ver el diseño en tres filas. Si utilizas Swift Package Manager, también puedes ejecutar `swift run mesa-plan Examples/desk.json`.

## Compila la app para Mac

Usa macOS 14 o posterior y Swift 6. Descarga el código y compílalo en tu Mac.

```sh
git clone https://github.com/peperoni437/mesa-ia.git
cd mesa-ia
bash Scripts/build.sh
open .build/mesa
```

El script genera el icono, compila para la arquitectura del equipo, firma la app localmente, verifica la firma y prepara un ZIP. La firma es ad hoc, sin Developer ID ni notarización de Apple. Mueve **Mesa IA.app** a Aplicaciones antes de concederle permisos y ábrela desde allí. No se añade al inicio de sesión.

1. Busca el icono de tres columnas en la barra de menús. Al arrancar, Mesa IA deja las ventanas como estaban.
2. Abre las ventanas en el mismo escritorio. En **Ventanas**, conserva ChatGPT, Claude y Gemini o cambia las apps. Puedes elegir varias veces la misma app si tiene varias ventanas. Separa las pestañas del navegador en ventanas distintas.
3. Elige **Pantalla** y **Disposición**. Comprueba los tamaños en **Vista previa**.
4. Pulsa **Organizar ventanas**. La primera vez, si confías en la app, [activa el permiso de Accesibilidad](https://support.apple.com/es-es/guide/mac-help/mh43185/mac) y vuelve a pulsar Organizar.
5. Si quieres usar el atajo global, activa **⌃⌥⌘3**. Con **Deshacer la última disposición** puedes volver a las posiciones y tamaños anteriores mientras la app siga abierta.

Si **Deshacer la última disposición** te pide Accesibilidad, concede el permiso y vuelve a elegir **Deshacer la última disposición**. Cada vez que **Organizar ventanas** termina con éxito, sustituye las posiciones guardadas.

## Ajustes útiles

| Objetivo | Cómo hacerlo |
| --- | --- |
| Dar protagonismo a la app central | En **Ventanas**, entra en la segunda, elige **Tamaño relativo** y marca 2×. Deja las otras a 1×. |
| Trabajar en un portátil estrecho | Quita una ventana, usa filas o reduce el margen y la separación. |
| Elegir monitor | Por defecto se usa la segunda pantalla si está disponible. Con una sola se usa la principal. También puedes elegir la pantalla bajo el puntero o fijar una hasta salir. |
| Comparar ventanas del navegador | Repite el navegador y abre una ventana por cada hueco. Mesa IA no consulta las pestañas ni las direcciones web. |
| Abrir las apps que falten | Activa **Abrir las apps que falten**. Si una app ya estaba en marcha pero no tenía ventanas, abre una manualmente. |
| Reproducir un problema de reparto | **Exportar disposición** guarda un JSON para `mesa-plan` con las medidas, sin nombres de apps, identificadores, nombres de pantallas ni contenido de las ventanas. |

Admite entre una y ocho ventanas. Prioriza las ventanas normales y visibles. Después valora si son la ventana principal, tienen el foco o ya están en la pantalla elegida. Omite diálogos y ventanas a pantalla completa o de tamaño fijo. Las ventanas ocultas y minimizadas solo se incluyen si activas esa opción. La vista previa y la exportación reflejan lo que has pedido. Los mínimos reales se detectan al colocar las ventanas.

## Límites

- Usa un escritorio normal. La app no modifica los escritorios de macOS, el Organizador Visual ni la pantalla completa. Si falta una ventana, comprueba que esté visible en el mismo escritorio.
- **Cancelar y restaurar** detiene el proceso en la siguiente comprobación. Si una ventana no recupera su estado, verás su número. Deshacer no reabre ventanas cerradas, no reconecta monitores y no cierra las apps que se hayan abierto. El orden al frente puede cambiar.
- El permiso de Accesibilidad es amplio. Mesa IA lo usa para leer y cambiar el tamaño, la posición y el estado de las ventanas. No solicita grabación de pantalla ni monitoriza el teclado. Consulta [privacidad y límites](SECURITY.md) antes de darle acceso.

Puedes probar [los ejemplos de terminal](docs/layout.md) o participar con [las pruebas y la guía de contribución](CONTRIBUTING.md).
