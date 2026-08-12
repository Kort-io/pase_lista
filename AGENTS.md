# Reglas de trabajo — Pase de lista

Este archivo gobierna todo el contenido de `C:\Users\cobei\Desktop\Pase de lista`.
Su propósito es indicar cómo modificar, probar y entregar la aplicación. La
descripción del producto, instalación, estado e historial pertenecen a
`README.md`; no deben mezclarse aquí como documentación para el usuario final.

## Alcance protegido

- Trabajar únicamente dentro de esta carpeta salvo instrucción explícita.
- No mover, borrar ni editar la web pausada, la app anterior, la presentación o
  cualquier material conservado en `C:\Users\cobei\Desktop\PPTX`.
- No reintroducir servidor, Internet, nube, Wi-Fi, cuentas ni telemetría. El pase
  de lista debe seguir siendo totalmente offline y usar BLE.
- Mantener Android e iPhone en la misma base Flutter. No reemplazar el proyecto
  por una PWA o una app exclusiva de Android.
- No programar suspensión, hibernación, apagado ni reinicio del equipo al
  terminar una tarea.
- No borrar APK anteriores ni otros archivos del usuario sin una solicitud
  explícita.

## Principios del producto que no se negocian

- El descubrimiento y el intercambio se realizan entre dispositivos cercanos
  mediante Bluetooth Low Energy.
- La propagación debe funcionar en cadena: A puede transmitir a B los registros
  conocidos y B puede llevar esa unión a C.
- La unión es idempotente y no duplica una matrícula normalizada.
- Los mensajes de otra sesión, alterados o fuera de límites deben rechazarse.
- Los datos se guardan localmente y la APK release no debe solicitar `INTERNET`.
- La interfaz debe explicar el estado real del radio; nunca afirmar que hubo
  sincronización si el transporte no la confirmó.
- Durante la sesión, la app se mantiene en primer plano, especialmente en iOS.

## Forma de trabajar

Antes de modificar código en una solicitud grande o delicada, comunicar un plan
breve con:

1. Qué se entendió.
2. Qué archivos o módulos se revisarán.
3. Qué no se tocará.
4. Riesgos posibles.
5. Cómo se verificará el resultado.

Después:

- Inspeccionar primero el estado actual y preservar cambios ajenos.
- Hacer el cambio mínimo que resuelva la solicitud.
- Conservar la arquitectura, nombres en español y estilo existentes.
- No agregar dependencias, permisos o servicios sin necesidad demostrable.
- No cambiar identificadores de paquete, firma, versión mínima o protocolo BLE
  de forma incidental.
- No declarar que algo funciona solo porque compila.

## Mapa técnico

- `lib/dominio/`: modelos, normalización, identidad y motor de propagación.
- `lib/datos/`: persistencia local.
- `lib/infraestructura/`: contrato Flutter con el transporte Bluetooth.
- `lib/control/`: coordinación de perfil, sesiones, BLE e historial.
- `lib/presentacion/`: interfaz y estados visibles.
- `android/`: permisos, advertising, scanning, GATT cliente/servidor y
  fragmentación nativa en Kotlin.
- `ios/`: central/peripheral CoreBluetooth y fragmentación nativa en Swift.
- `test/`: pruebas del dominio y de widgets.

Al cambiar el protocolo, mantener compatibles Android, iOS y Dart: UUID,
versión de trama, encabezado, tamaño de fragmento, límites y formato del
mensaje. Un cambio aplicado en una sola plataforma se considera incompleto.

## Verificación obligatoria

Toda solicitud que modifique código, dependencias, configuración nativa o
comportamiento de la app debe terminar con estas puertas, en este orden:

1. Formatear los archivos Dart modificados.
2. Ejecutar `flutter analyze` sin hallazgos.
3. Ejecutar `flutter test` y conservar las seis pruebas existentes.
4. Agregar o actualizar pruebas si cambió la lógica.
5. Compilar con `flutter build apk --release`.
6. Abrir un emulador desde Android Studio, instalar la APK release y hacer una
   prueba de humo real.
7. Revisar logcat si aparece un cierre, bloqueo, error de permisos o fallo BLE.

La prueba de humo Android debe cubrir, según lo afectado:

- Inicio y permisos.
- Alta o recuperación del perfil.
- Crear y unirse a una sesión.
- Registro propio, listado y deduplicación.
- Historial y reapertura después de reiniciar la app.
- Copia CSV.

Un emulador no valida el radio BLE. Si se toca Bluetooth, propagación,
fragmentación, permisos o interoperabilidad, ejecutar además:

- Prueba bidireccional en dos teléfonos físicos.
- Prueba A → B → C en tres teléfonos físicos, sin duplicados.
- Prueba Android ↔ iPhone antes de afirmar compatibilidad completa.

La parte iOS se compila y prueba en macOS con Xcode y un iPhone físico. Si ese
entorno no está disponible, registrar la validación iOS como pendiente en el
README y en la entrega; nunca presentarla como realizada.

Una solicitud exclusivamente documental no obliga a recompilar la app, pero sí
a comprobar rutas, nombres, comandos y hechos técnicos que se documenten.

## Entrega de APK

- Entregar únicamente la variante `release`; nunca entregar `debug` o `profile`.
- Release es la compilación optimizada, sin herramientas de depuración y
  normalmente más ligera y rápida que debug.
- El archivo final se coloca siempre en la raíz del proyecto con el nombre
  exacto `Pase List XX.apk`.
- `XX` es un contador decimal con mínimo dos dígitos: `00`, `01`, `02`… `99`,
  `100`.
- Para una nueva entrega, buscar los APK `Pase List *.apk`, tomar el número más
  alto y sumar uno. Nunca sobrescribir una entrega anterior.
- Cada APK entregada debe provenir de una compilación release nueva realizada
  después de aprobar las pruebas de esa solicitud.
- Incrementar también el número de compilación de `version:` en `pubspec.yaml`.
  El contador del nombre y la versión interna son datos distintos; registrar
  ambos en el README.
- Copiar `build\app\outputs\flutter-apk\app-release.apk` a la raíz con el nombre
  numerado solo después de completar la validación.
- Calcular tamaño y SHA-256 del archivo final y actualizar la sección “Entrega
  actual” del README. No crear nuevamente `SHA256.txt`.
- Verificar que el manifiesto final release no contenga permiso `INTERNET`.
- La firma actual es de desarrollo. No publicar en Play Store ni presentar como
  build de producción hasta configurar y proteger un keystore propio.

La entrega vigente al crear estas reglas es `Pase List 00.apk`. Una tarea solo
de documentación no incrementa el contador ni genera otro APK.

## README e historial obligatorio

`README.md` es la única fuente para:

- Propósito y funcionamiento del producto.
- Compatibilidad Android/iPhone y límites conocidos.
- Instalación, uso, compilación y pruebas.
- Estado real de validación.
- Entrega actual, tamaño, versión y SHA-256.
- Línea del tiempo.

Después de cada solicitud completada, actualizar la sección `## Línea del
tiempo` del README:

- Agregar una entrada breve con fecha, APK asociada si existe, cambio y pruebas
  realizadas.
- Mantener orden cronológico ascendente.
- Dejar siempre el cambio más reciente hasta abajo.
- No borrar ni reescribir entradas anteriores salvo para corregir un dato
  objetivamente falso; si se corrige, dejar constancia en una entrada nueva.
- La línea del tiempo debe seguir siendo la última sección del README.

No volver a crear `ENTREGA.md`, `PRODUCT.md` ni `SHA256.txt`; su contenido ya
está consolidado en el README.

## Regla de Git

Repositorio oficial:

- URL: `https://github.com/Kort-io/pase_lista.git`
- Remoto local: `origin`
- Rama principal: `main`

El contador de la APK determina cuándo se permite guardar una entrega en Git:

- Solo hacer `commit` y `push` cuando el número de `Pase List XX.apk` sea
  múltiplo de 10: `00`, `10`, `20`, `30`…
- En entregas intermedias (`01`–`09`, `11`–`19`, etc.), no hacer commit ni push.
- Ejecutar commit y push desde Git Bash, después de aprobar todas las pruebas y
  verificar el APK final.
- Antes del commit revisar `git status` y no incluir archivos ajenos, secretos,
  cachés, builds intermedios ni cambios fuera del proyecto.
- Usar un mensaje de commit claro en español que incluya la entrega.
- Hacer push únicamente a la rama y remoto ya configurados; nunca usar
  `--force` ni crear/modificar remotos sin autorización.
- Si la carpeta aún no contiene `.git`, está autorizado inicializarla con rama
  `main` y agregar como `origin` únicamente el repositorio oficial indicado
  arriba.
- Si el remoto ya contiene historial, hacer `fetch` y revisarlo antes de
  integrar. No sobrescribirlo ni forzar el push.
- No cambiar la URL de `origin`, crear otro remoto o publicar en otro
  repositorio sin instrucción explícita.

`00` cuenta matemáticamente como múltiplo de 10 y corresponde a la publicación
inicial del proyecto en el repositorio oficial.

## Cierre de cada solicitud

La respuesta final debe indicar:

1. Qué cambió.
2. Archivos modificados.
3. Pruebas ejecutadas y su resultado real.
4. Ruta absoluta del nuevo APK, si hubo entrega.
5. SHA-256 del APK, si hubo entrega.
6. Pendientes o límites, especialmente pruebas físicas o iOS.
7. Si correspondía múltiplo de 10, resultado real del commit y push.

No cerrar con “listo” si falta una puerta obligatoria y no ocultar pruebas que
no pudieron ejecutarse.
