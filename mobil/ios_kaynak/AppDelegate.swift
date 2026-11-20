import AVFoundation
import CoreMotion
import Flutter
import UIKit
import VisionKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
    private let takip = HareketAkisi()
    private var kanal: FlutterEventChannel?
    private var qrKanali: FlutterMethodChannel?
    private var tarayici: AnyObject?

    func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
        GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
        let kanal = FlutterEventChannel(
            name: "kapali_alan/hareket",
            binaryMessenger: engineBridge.applicationRegistrar.messenger()
        )
        kanal.setStreamHandler(takip)
        self.kanal = kanal

        guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "KapaliAlanQR") else { return }
        let qrKanali = FlutterMethodChannel(name: "kapali_alan/qr", binaryMessenger: registrar.messenger())
        qrKanali.setMethodCallHandler { [weak self] call, sonuc in
            guard call.method == "tara" else {
                sonuc(FlutterMethodNotImplemented)
                return
            }
            guard let self, #available(iOS 16.0, *), DataScannerViewController.isSupported,
                  let ekran = registrar.viewController, ekran.viewIfLoaded?.window != nil else {
                sonuc(FlutterError(code: "kamera", message: "QR tarayıcı bu cihazda kullanılamıyor.", details: nil))
                return
            }
            guard self.tarayici == nil, ekran.presentedViewController == nil else {
                sonuc(FlutterError(code: "mesgul", message: "Kamera zaten açık.", details: nil))
                return
            }
            let tarayici = QrTarayici(sonuc: sonuc) { [weak self] in self?.tarayici = nil }
            self.tarayici = tarayici
            tarayici.ac(ekran)
        }
        self.qrKanali = qrKanali
    }
}

@available(iOS 16.0, *)
@MainActor
private final class QrTarayici: NSObject, DataScannerViewControllerDelegate {
    private var sonuc: FlutterResult?
    private let kapanis: () -> Void
    private var ekran: DataScannerViewController?

    init(sonuc: @escaping FlutterResult, kapanis: @escaping () -> Void) {
        self.sonuc = sonuc
        self.kapanis = kapanis
    }

    func ac(_ sunucu: UIViewController) {
        Task {
            let izin = await AVCaptureDevice.requestAccess(for: .video)
            guard izin, DataScannerViewController.isAvailable else {
                bitir(FlutterError(code: "izin", message: "QR okumak için iPhone ayarlarından kamera erişimini açın.", details: nil))
                return
            }
            let ekran = DataScannerViewController(
                recognizedDataTypes: [.barcode(symbologies: [.qr])],
                qualityLevel: .balanced,
                recognizesMultipleItems: false,
                isGuidanceEnabled: true,
                isHighlightingEnabled: true
            )
            self.ekran = ekran
            ekran.delegate = self
            ekran.modalPresentationStyle = .fullScreen
            let kapat = UIButton(type: .system)
            kapat.setTitle("Kapat", for: .normal)
            kapat.configuration = .filled()
            kapat.addTarget(self, action: #selector(iptal), for: .touchUpInside)
            kapat.translatesAutoresizingMaskIntoConstraints = false
            ekran.overlayContainerView.addSubview(kapat)
            NSLayoutConstraint.activate([
                kapat.topAnchor.constraint(equalTo: ekran.view.safeAreaLayoutGuide.topAnchor, constant: 12),
                kapat.trailingAnchor.constraint(equalTo: ekran.overlayContainerView.trailingAnchor, constant: -16),
            ])
            sunucu.present(ekran, animated: true) {
                do {
                    try ekran.startScanning()
                } catch {
                    self.kameraHatasi()
                }
            }
        }
    }

    func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem],
                     allItems: [RecognizedItem]) {
        for item in addedItems {
            if case .barcode(let kod) = item, let metin = kod.payloadStringValue {
                bitir(metin)
                return
            }
        }
    }

    func dataScanner(_ dataScanner: DataScannerViewController,
                     becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable) {
        kameraHatasi()
    }

    private func kameraHatasi() {
        bitir(FlutterError(code: "kamera", message: "Kamera açılamadı veya bağlantı kesildi.", details: nil))
    }

    @objc private func iptal() { bitir(nil) }

    private func bitir(_ deger: Any?) {
        guard let sonuc else { return }
        self.sonuc = nil
        let tamamla = {
            self.kapanis()
            sonuc(deger)
        }
        if let ekran {
            ekran.stopScanning()
            ekran.dismiss(animated: true, completion: tamamla)
        } else {
            tamamla()
        }
    }
}

private final class HareketAkisi: NSObject, FlutterStreamHandler {
    private let hareket = CMMotionManager()
    private let adimSayac = CMPedometer()
    private var oturum = UUID()
    private var ilkAci: Double?
    private var yonGecmisi: [(zaman: Date, donus: Double?)] = []
    private var sonOrnek: TimeInterval = 0
    private var sabitBaslangic: (zaman: TimeInterval, aci: Double)?

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        durdur()
        guard CMPedometer.isStepCountingAvailable(), hareket.isDeviceMotionAvailable else {
            // Flutter, onListen dönüşündeki hatayı akış dinleyicisine iletmez.
            events(FlutterError(code: "sensor", message: "Adım veya yön sensörü kullanılamıyor.", details: nil))
            return nil
        }
        let izin = CMPedometer.authorizationStatus()
        guard izin != .denied, izin != .restricted else {
            events(FlutterError(code: "izin", message: "Hareket ve Fitness erişimini iPhone ayarlarından açın.", details: nil))
            return nil
        }

        let kimlik = oturum
        hareket.deviceMotionUpdateInterval = 1.0 / 30
        hareket.startDeviceMotionUpdates(using: .xArbitraryZVertical, to: .main) { [weak self] veri, hata in
            guard let self, self.oturum == kimlik else { return }
            guard let veri, hata == nil else {
                self.durdur()
                events(FlutterError(code: "yon", message: "Yön sensörü okunamadı.", details: nil))
                return
            }
            // Telefonun üst kenarının yatay düzlemdeki yönü.
            let matris = veri.attitude.rotationMatrix
            let yatay = hypot(matris.m21, matris.m22) > 0.65
            let zaman = Date(timeIntervalSinceNow: veri.timestamp - ProcessInfo.processInfo.systemUptime)
            let aci = -atan2(matris.m22, matris.m21) * 180 / Double.pi
            guard let ilk = self.ilkAci else {
                guard yatay else {
                    self.sabitBaslangic = nil
                    return
                }
                if let sabit = self.sabitBaslangic,
                   abs((aci - sabit.aci).remainder(dividingBy: 360)) < 8 {
                    if veri.timestamp - sabit.zaman >= 0.6 {
                        self.ilkAci = aci
                        self.yonGecmisi.append((zaman, 0))
                        self.sonOrnek = veri.timestamp
                        events(["kalibre": true])
                        self.adimlariDinle(kimlik, events)
                    }
                } else {
                    self.sabitBaslangic = (veri.timestamp, aci)
                }
                return
            }
            guard veri.timestamp - self.sonOrnek >= 0.1 else { return }
            self.sonOrnek = veri.timestamp
            let donus = yatay ? aci - ilk : nil
            self.yonGecmisi.append((zaman, donus))
            let gecmisSiniri = zaman.addingTimeInterval(-20)
            self.yonGecmisi.removeAll { $0.zaman < gecmisSiniri }
            var olay: [String: Any] = ["yon": true]
            if let donus { olay["donus"] = donus }
            events(olay)
        }
        return nil
    }

    private func adimlariDinle(_ kimlik: UUID, _ events: @escaping FlutterEventSink) {
        adimSayac.startUpdates(from: Date()) { [weak self] veri, hata in
            DispatchQueue.main.async {
                guard let self, self.oturum == kimlik else { return }
                guard let veri, hata == nil else {
                    self.durdur()
                    events(FlutterError(code: "adim", message: "Adım sayacı okunamadı. Hareket ve Fitness iznini kontrol edin.", details: nil))
                    return
                }
                var olay: [String: Any] = ["adim": veri.numberOfSteps]
                // Gecikmeli adım bildirimini adım aralığının sonundaki yönle eşleştir.
                if let ornek = self.yonGecmisi.last(where: { $0.zaman <= veri.endDate }),
                   veri.endDate.timeIntervalSince(ornek.zaman) <= 1,
                   let donus = ornek.donus {
                    olay["donus"] = donus
                }
                events(olay)
            }
        }
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        durdur()
        return nil
    }

    private func durdur() {
        oturum = UUID()
        hareket.stopDeviceMotionUpdates()
        adimSayac.stopUpdates()
        ilkAci = nil
        yonGecmisi.removeAll()
        sabitBaslangic = nil
        sonOrnek = 0
    }
}
