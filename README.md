# Pase de lista offline

Aplicación Flutter para pasar lista entre teléfonos Android y iPhone mediante
Bluetooth Low Energy (BLE). No usa servidor, Internet, cuenta, datos móviles ni
red Wi-Fi: los registros se guardan localmente y se intercambian directamente
entre dispositivos cercanos.

La aplicación web anterior está pausada. Este proyecto nativo es independiente
y contiene únicamente lo necesario para el pase de lista offline. No se deben
mover ni borrar desde aquí los proyectos anteriores.

## Estado actual

- Plataforma objetivo: Android 8.0 o posterior (API 26+) y iOS 13 o posterior.
- Android: `Pase List 00.apk` compilado en modo release, instalado y recorrido
  en un emulador Pixel 7 Pro.
- iPhone: implementación CoreBluetooth incluida en el código fuente. Su
  compilación, firma y prueba requieren macOS, Xcode y un iPhone físico.
- Interoperabilidad BLE real: pendiente de validar con teléfonos físicos. Los
  emuladores sirven para la interfaz, persistencia e instalación, pero no
  reproducen de forma fiable el radio Bluetooth.
- La compilación release Android actual usa una firma de desarrollo. Sirve para
  instalación directa y pruebas, pero antes de publicar en una tienda debe
  configurarse una firma privada de producción.

El requisito del producto es funcionar en Android y iPhone con la misma base
Flutter. No se considerará validación multiplataforma completa hasta probar el
intercambio Android ↔ iPhone en dispositivos físicos.

## Cómo funciona

1. El docente crea una lista y comparte el código de ocho caracteres.
2. Cada asistente registra nombre y matrícula una sola vez en su teléfono.
3. Los dispositivos que usan el mismo código se encuentran por BLE.
4. Al encontrarse, intercambian todos los registros que ya conocen.
5. Cada teléfono combina la información y elimina matrículas repetidas.
6. La unión vuelve a propagarse a otros dispositivos.

Un teléfono no necesita encontrar a todo el grupo. Si A encuentra a B y después
B encuentra a C, C recibe también los registros conocidos por A. Esta
propagación en cadena permite cubrir grupos grandes mediante encuentros
sucesivos.

## Funciones incluidas

- Crear una lista o unirse mediante un código de ocho caracteres.
- Descubrimiento e intercambio local por BLE.
- Propagación A → B → C sin duplicar matrículas normalizadas.
- Historial local de sesiones y reapertura de registros.
- Estados visibles de Bluetooth y conexiones.
- Copia de la lista en formato CSV.
- Interfaz adaptable a distintos tamaños de teléfono.
- Mensajes firmados con HMAC-SHA256 y rechazo de cargas manipuladas, mensajes
  de otra sesión o mensajes demasiado grandes.

## Privacidad y límites de seguridad

- El perfil y las listas permanecen guardados en el dispositivo.
- Nombre y matrícula se comparten únicamente por Bluetooth con dispositivos
  cercanos que estén usando el mismo código de sesión.
- La APK release no solicita permiso de Internet.
- El código de sesión separa las listas, pero no sustituye una autenticación
  institucional. Una persona que conozca el código puede intentar unirse.
- La app debe permanecer abierta durante el pase de lista, especialmente en
  iPhone, debido a las restricciones de BLE en segundo plano.
- El Bluetooth y los permisos de dispositivos cercanos deben estar activados.

## Estructura del proyecto

```text
android/                         Implementación Android y transporte GATT/BLE
ios/                             Implementación iOS con CoreBluetooth
lib/
  control/                       Flujo de listas y coordinación
  datos/                         Persistencia local
  dominio/                       Modelos y propagación sin duplicados
  infraestructura/              Puente Flutter ↔ Bluetooth nativo
  presentacion/                  Pantallas y componentes visuales
test/                            Pruebas unitarias y de widgets
AGENTS.md                        Reglas para trabajar y entregar el proyecto
README.md                        Producto, uso, estado e historial
Pase List XX.apk                 Entregas Android release numeradas
```

## Usar la aplicación

### Android

1. Instala el APK con la numeración más alta que se encuentre en la raíz.
2. Autoriza Bluetooth y dispositivos cercanos cuando Android lo solicite.
3. Abre la aplicación, guarda el perfil y crea una lista o escribe el código
   compartido por el docente.
4. Mantén la aplicación abierta durante la sincronización.

Entrega actual:

- Archivo: `Pase List 00.apk`
- Tipo: APK release para instalación directa
- Tamaño: 48,821,620 bytes
- SHA-256: `5E68C1D1D864D99A1F4F576506DE3336A8E43FD2E057E404ECB768A6B7D7F59A`

### iPhone

Apple no permite generar ni firmar una aplicación iOS desde Windows. En una Mac
con Flutter y Xcode:

1. Ejecuta `flutter pub get` en la raíz del proyecto.
2. Abre `ios/Runner.xcworkspace` en Xcode.
3. Selecciona el equipo de firma y ajusta el identificador de paquete si es
   necesario.
4. Ejecuta la aplicación en un iPhone físico.
5. Autoriza Bluetooth y prueba una sesión contra otro teléfono.

CoreBluetooth forma parte de iOS; no se necesita un SDK nativo de terceros.

## Desarrollo y verificación

Requisitos principales:

- Flutter 3.44.4 o una versión compatible con Dart 3.12.2.
- Android Studio, Android SDK y Java 17 para Android.
- macOS y Xcode para compilar o firmar iOS.

Comprobaciones base:

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

Después de un cambio funcional se debe instalar el APK release en un emulador
abierto desde Android Studio y recorrer, como mínimo: permisos, perfil, crear o
unirse a una lista, registrar asistencia, historial, reapertura y copia CSV.

Si cambia Bluetooth, propagación o compatibilidad nativa, también se necesita
una prueba física:

- Dos teléfonos para envío y recepción BLE.
- Tres teléfonos para confirmar propagación A → B → C y deduplicación.
- Al menos un Android y un iPhone para aceptar interoperabilidad completa.

Las pruebas automatizadas actuales cubren seis casos: pantalla inicial,
propagación A-B-C, deduplicación, aislamiento entre sesiones, rechazo de carga
manipulada y normalización de matrículas.

## Repositorio

Repositorio oficial: [Kort-io/pase_lista](https://github.com/Kort-io/pase_lista)

Las entregas se registran en Git cada diez APK: `00`, `10`, `20`, `30`… Las
versiones intermedias se conservan como entregas locales numeradas y se agrupan
en el siguiente corte de Git.

## Para qué sirve el SHA-256

SHA-256 es la huella del APK. Permite confirmar que el archivo no se corrompió
ni fue modificado después de compilarlo. No es necesario para instalar o
ejecutar la app; se conserva aquí como dato de verificación de cada entrega.

En PowerShell:

```powershell
Get-FileHash ".\Pase List 00.apk" -Algorithm SHA256
```

El valor obtenido debe coincidir exactamente con el registrado en la entrega
actual.

## Línea del tiempo

Esta sección es acumulativa. Cada cambio nuevo se agrega al final y no se
eliminan entradas anteriores.

- 2026-08-12 — `Pase List 00.apk`: primera entrega Android release; análisis y
  seis pruebas aprobadas, instalación y flujo principal verificados en un
  emulador Pixel 7 Pro. Se incluyó la implementación iOS, pendiente de firma y
  prueba física en macOS/iPhone.
- 2026-08-12 — Se consolidaron producto, entrega y checksum en este README; se
  añadió `AGENTS.md` con las reglas de pruebas, versionado, Git y protección del
  proyecto. El APK 00 no fue recompilado ni modificado.
- 2026-08-12 — Se vinculó la entrega `Pase List 00.apk` con el repositorio
  oficial `Kort-io/pase_lista` y, por corresponder al corte 00, se publicó como
  entrega inicial de la rama `main`.
