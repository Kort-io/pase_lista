import CoreBluetooth
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var transporte: TransporteBleIOS?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let canal = FlutterMethodChannel(
      name: "mx.edu.utsjr.pase_lista/bluetooth",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    let transporte = TransporteBleIOS(canal: canal)
    self.transporte = transporte
    canal.setMethodCallHandler { llamada, resultado in
      switch llamada.method {
      case "iniciar":
        guard
          let argumentos = llamada.arguments as? [String: Any],
          let idNodo = argumentos["idNodo"] as? String,
          let nombre = argumentos["nombre"] as? String
        else {
          resultado(FlutterError(code: "argumentos", message: "Faltan datos del nodo.", details: nil))
          return
        }
        resultado(transporte.iniciar(idNodo: idNodo, nombre: nombre))
      case "enviar":
        if let argumentos = llamada.arguments as? [String: Any],
           let mensaje = argumentos["mensaje"] as? String {
          transporte.enviar(mensaje)
        }
        resultado(nil)
      case "detener":
        transporte.detener()
        resultado(nil)
      default:
        resultado(FlutterMethodNotImplemented)
      }
    }
  }
}

final class TransporteBleIOS: NSObject {
  private static let uuidServicio = CBUUID(string: "7F3B1001-B7D5-4D5A-9EF1-6C6F7E2A0001")
  private static let uuidDatos = CBUUID(string: "7F3B1001-B7D5-4D5A-9EF1-6C6F7E2A0002")
  private static let versionTrama: UInt8 = 1
  private static let cabecera = 9
  private static let cargaPorTrama = 128
  private static let maximoPartes = 4096
  private static let maximoMensaje = 512 * 1024

  private struct Ensamble {
    var partes: [Data?]
    var recibidas = 0
    let creadoEn = Date()
  }

  private let canal: FlutterMethodChannel
  private var gestorCentral: CBCentralManager!
  private var gestorPeriferico: CBPeripheralManager!
  private var caracteristicaLocal: CBMutableCharacteristic?
  private var perifericos: [UUID: CBPeripheral] = [:]
  private var caracteristicasRemotas: [UUID: CBCharacteristic] = [:]
  private var suscriptores: [UUID: CBCentral] = [:]
  private var colasEscritura: [UUID: [Data]] = [:]
  private var escriturasEnCurso: Set<UUID> = []
  private var enfriamiento: [UUID: Date] = [:]
  private var colaNotificaciones: [(CBCentral, Data)] = []
  private var ensambles: [String: Ensamble] = [:]
  private var contadorMensaje: UInt32 = 1
  private var solicitado = false
  private var iniciado = false
  private var idNodo = ""
  private var nombreNodo = ""

  init(canal: FlutterMethodChannel) {
    self.canal = canal
    super.init()
    gestorCentral = CBCentralManager(delegate: self, queue: .main)
    gestorPeriferico = CBPeripheralManager(delegate: self, queue: .main)
  }

  func iniciar(idNodo: String, nombre: String) -> [String: Any] {
    detener()
    self.idNodo = idNodo
    self.nombreNodo = nombre
    solicitado = true
    prepararSiEsPosible()
    if iniciado { return ["estado": "activo"] }
    return ["estado": "solicitando_permisos"]
  }

  func detener() {
    solicitado = false
    iniciado = false
    gestorCentral?.stopScan()
    perifericos.values.forEach { gestorCentral?.cancelPeripheralConnection($0) }
    gestorPeriferico?.stopAdvertising()
    gestorPeriferico?.removeAllServices()
    perifericos.removeAll()
    caracteristicasRemotas.removeAll()
    suscriptores.removeAll()
    colasEscritura.removeAll()
    escriturasEnCurso.removeAll()
    enfriamiento.removeAll()
    colaNotificaciones.removeAll()
    ensambles.removeAll()
    caracteristicaLocal = nil
  }

  func enviar(_ mensaje: String) {
    guard iniciado, let datos = mensaje.data(using: .utf8), !datos.isEmpty else { return }
    let tramas = fragmentar(datos)
    for (id, periferico) in perifericos where caracteristicasRemotas[id] != nil {
      colasEscritura[id, default: []].append(contentsOf: tramas)
      vaciarEscritura(periferico)
    }
    for central in suscriptores.values {
      colaNotificaciones.append(contentsOf: tramas.map { (central, $0) })
    }
    vaciarNotificaciones()
  }

  private func prepararSiEsPosible() {
    guard solicitado, !iniciado else { return }
    guard gestorCentral.state == .poweredOn, gestorPeriferico.state == .poweredOn else {
      if gestorCentral.state == .unsupported || gestorPeriferico.state == .unsupported {
        emitirEstado("no_disponible", detalle: "Este iPhone no permite Bluetooth Low Energy.")
      } else if gestorCentral.state == .unauthorized || gestorPeriferico.state == .unauthorized {
        emitirEstado("no_disponible", detalle: "Autoriza Bluetooth en Configuracion.")
      }
      return
    }
    iniciado = true
    let caracteristica = CBMutableCharacteristic(
      type: Self.uuidDatos,
      properties: [.write, .writeWithoutResponse, .notify],
      value: nil,
      permissions: [.writeable]
    )
    let servicio = CBMutableService(type: Self.uuidServicio, primary: true)
    servicio.characteristics = [caracteristica]
    caracteristicaLocal = caracteristica
    gestorPeriferico.add(servicio)
    gestorCentral.scanForPeripherals(
      withServices: [Self.uuidServicio],
      options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
    )
    emitirEstado("activo")
  }

  private func fragmentar(_ contenido: Data) -> [Data] {
    guard contenido.count <= Self.maximoMensaje else {
      emitirError("La lista supera el limite de intercambio Bluetooth.")
      return []
    }
    let total = max(1, Int(ceil(Double(contenido.count) / Double(Self.cargaPorTrama))))
    let id = contadorMensaje
    contadorMensaje &+= 1
    return (0..<total).map { indice in
      let inicio = indice * Self.cargaPorTrama
      let fin = min(contenido.count, inicio + Self.cargaPorTrama)
      var trama = Data([Self.versionTrama])
      trama.append(UInt8((id >> 24) & 0xff))
      trama.append(UInt8((id >> 16) & 0xff))
      trama.append(UInt8((id >> 8) & 0xff))
      trama.append(UInt8(id & 0xff))
      trama.append(UInt8((indice >> 8) & 0xff))
      trama.append(UInt8(indice & 0xff))
      trama.append(UInt8((total >> 8) & 0xff))
      trama.append(UInt8(total & 0xff))
      if inicio < fin { trama.append(contenido.subdata(in: inicio..<fin)) }
      return trama
    }
  }

  private func recibirTrama(origen: String, datos: Data) {
    guard datos.count >= Self.cabecera, datos[0] == Self.versionTrama else { return }
    let id = UInt32(datos[1]) << 24 | UInt32(datos[2]) << 16 | UInt32(datos[3]) << 8 | UInt32(datos[4])
    let indice = Int(datos[5]) << 8 | Int(datos[6])
    let total = Int(datos[7]) << 8 | Int(datos[8])
    guard total > 0, total <= Self.maximoPartes, indice < total else { return }
    let clave = "\(origen):\(id)"
    if ensambles.count > 128 { limpiarEnsambles() }
    var ensamble = ensambles[clave] ?? Ensamble(partes: Array(repeating: nil, count: total))
    guard ensamble.partes.count == total, ensamble.partes[indice] == nil else { return }
    ensamble.partes[indice] = datos.subdata(in: Self.cabecera..<datos.count)
    ensamble.recibidas += 1
    ensambles[clave] = ensamble
    guard ensamble.recibidas == total else { return }
    var completo = Data()
    ensamble.partes.forEach { if let parte = $0 { completo.append(parte) } }
    ensambles.removeValue(forKey: clave)
    guard completo.count <= Self.maximoMensaje, let mensaje = String(data: completo, encoding: .utf8) else { return }
    emitir(["tipo": "datos", "mensaje": mensaje])
  }

  private func limpiarEnsambles() {
    let limite = Date().addingTimeInterval(-60)
    ensambles = ensambles.filter { $0.value.creadoEn >= limite }
    if ensambles.count > 128 { ensambles.removeAll() }
  }

  private func vaciarEscritura(_ periferico: CBPeripheral) {
    guard let caracteristica = caracteristicasRemotas[periferico.identifier] else { return }
    guard !escriturasEnCurso.contains(periferico.identifier) else { return }
    var cola = colasEscritura[periferico.identifier] ?? []
    guard !cola.isEmpty else { return }
    let trama = cola.removeFirst()
    colasEscritura[periferico.identifier] = cola
    escriturasEnCurso.insert(periferico.identifier)
    periferico.writeValue(trama, for: caracteristica, type: .withResponse)
  }

  private func vaciarNotificaciones() {
    guard let caracteristica = caracteristicaLocal else { return }
    while !colaNotificaciones.isEmpty {
      let (central, trama) = colaNotificaciones[0]
      guard gestorPeriferico.updateValue(trama, for: caracteristica, onSubscribedCentrals: [central]) else { return }
      colaNotificaciones.removeFirst()
    }
  }

  private func emitir(_ evento: [String: Any]) {
    DispatchQueue.main.async { self.canal.invokeMethod("evento", arguments: evento) }
  }

  private func emitirEstado(_ estado: String, detalle: String? = nil) {
    var evento: [String: Any] = ["tipo": "estado", "estado": estado]
    if let detalle { evento["detalle"] = detalle }
    emitir(evento)
  }

  private func emitirConexion(_ id: String) { emitir(["tipo": "conectado", "id": id]) }
  private func emitirDesconexion(_ id: String) { emitir(["tipo": "desconectado", "id": id]) }
  private func emitirError(_ detalle: String) { emitir(["tipo": "error", "detalle": detalle]) }
}

extension TransporteBleIOS: CBCentralManagerDelegate {
  func centralManagerDidUpdateState(_ central: CBCentralManager) {
    prepararSiEsPosible()
  }

  func centralManager(
    _ central: CBCentralManager,
    didDiscover peripheral: CBPeripheral,
    advertisementData: [String: Any],
    rssi RSSI: NSNumber
  ) {
    guard perifericos.count < 4 else { return }
    if let limite = enfriamiento[peripheral.identifier], limite > Date() { return }
    guard perifericos[peripheral.identifier] == nil else { return }
    perifericos[peripheral.identifier] = peripheral
    peripheral.delegate = self
    central.connect(peripheral, options: nil)
  }

  func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
    peripheral.discoverServices([Self.uuidServicio])
  }

  func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
    perifericos.removeValue(forKey: peripheral.identifier)
  }

  func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
    perifericos.removeValue(forKey: peripheral.identifier)
    caracteristicasRemotas.removeValue(forKey: peripheral.identifier)
    colasEscritura.removeValue(forKey: peripheral.identifier)
    escriturasEnCurso.remove(peripheral.identifier)
    emitirDesconexion("c:\(peripheral.identifier.uuidString)")
  }
}

extension TransporteBleIOS: CBPeripheralDelegate {
  func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
    guard error == nil else { return }
    peripheral.services?.filter { $0.uuid == Self.uuidServicio }.forEach {
      peripheral.discoverCharacteristics([Self.uuidDatos], for: $0)
    }
  }

  func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
    guard error == nil, let caracteristica = service.characteristics?.first(where: { $0.uuid == Self.uuidDatos }) else { return }
    caracteristicasRemotas[peripheral.identifier] = caracteristica
    peripheral.setNotifyValue(true, for: caracteristica)
    emitirConexion("c:\(peripheral.identifier.uuidString)")
    vaciarEscritura(peripheral)
    DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self, weak peripheral] in
      guard let self, let peripheral else { return }
      guard self.perifericos[peripheral.identifier] === peripheral else { return }
      self.enfriamiento[peripheral.identifier] = Date().addingTimeInterval(25)
      self.gestorCentral.cancelPeripheralConnection(peripheral)
    }
  }

  func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
    guard error == nil, let valor = characteristic.value else { return }
    recibirTrama(origen: "c:\(peripheral.identifier.uuidString)", datos: valor)
  }

  func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
    escriturasEnCurso.remove(peripheral.identifier)
    if let error {
      emitirError("No se pudo escribir a un dispositivo cercano: \(error.localizedDescription)")
    }
    vaciarEscritura(peripheral)
  }
}

extension TransporteBleIOS: CBPeripheralManagerDelegate {
  func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
    prepararSiEsPosible()
  }

  func peripheralManager(_ peripheral: CBPeripheralManager, didAdd service: CBService, error: Error?) {
    guard error == nil, iniciado else {
      if let error { emitirError("No se pudo publicar el servicio BLE: \(error.localizedDescription)") }
      return
    }
    peripheral.startAdvertising([CBAdvertisementDataServiceUUIDsKey: [Self.uuidServicio]])
  }

  func peripheralManager(
    _ peripheral: CBPeripheralManager,
    central: CBCentral,
    didSubscribeTo characteristic: CBCharacteristic
  ) {
    suscriptores[central.identifier] = central
    emitirConexion("p:\(central.identifier.uuidString)")
  }

  func peripheralManager(
    _ peripheral: CBPeripheralManager,
    central: CBCentral,
    didUnsubscribeFrom characteristic: CBCharacteristic
  ) {
    suscriptores.removeValue(forKey: central.identifier)
    emitirDesconexion("p:\(central.identifier.uuidString)")
  }

  func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveWrite requests: [CBATTRequest]) {
    for request in requests {
      guard request.characteristic.uuid == Self.uuidDatos, let valor = request.value else {
        peripheral.respond(to: request, withResult: .requestNotSupported)
        continue
      }
      recibirTrama(origen: "p:\(request.central.identifier.uuidString)", datos: valor)
      peripheral.respond(to: request, withResult: .success)
    }
  }

  func peripheralManagerIsReady(toUpdateSubscribers peripheral: CBPeripheralManager) {
    vaciarNotificaciones()
  }
}
