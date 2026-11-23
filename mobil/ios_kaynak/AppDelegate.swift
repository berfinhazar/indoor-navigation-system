import AVFoundation
import CoreMotion
import Flutter
import UIKit
import VisionKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
    private let takip = HareketAkisi()
    private let kalibrasyon = AdimKalibrasyonu()
    private var kanal: FlutterEventChannel?
    private var qrKanali: FlutterMethodChannel?
    private var kalibrasyonKanali: FlutterMethodChannel?
    private var tarayici: AnyObject?

    func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
        GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
        let kanal = FlutterEventChannel(
            name: "kapali_alan/hareket",
            binaryMessenger: engineBridge.applicationRegistrar.messenger()
        )
        kanal.setStreamHandler(takip)
        self.kanal = kanal
        let kalibrasyonKanali = FlutterMethodChannel(
            name: "kapali_alan/kalibrasyon",
            binaryMessenger: engineBridge.applicationRegistrar.messenger()
        )
        kalibrasyonKanali.setMethodCallHandler { [weak self] call, sonuc in
            guard let self else {
                sonuc(FlutterMethodNotImplemented)
                return
            }
            self.kalibrasyon.isle(call, sonuc)
        }
        self.kalibrasyonKanali = kalibrasyonKanali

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

private enum HareketHesabi {
    static func yon(gy: Double, gz: Double, m21: Double, m22: Double,
                    m31: Double, m32: Double) -> Double? {
        // Yerçekimine ve cihazın sağ eksenine dik olan ileri vektör (0, -gz, gy).
        // Ekran yukarıyken +Y, ekran kullanıcıya dönük ve dikken -Z ağır basar.
        let x = -gz * m21 + gy * m31
        let y = -gz * m22 + gy * m32
        guard x.isFinite, y.isFinite, hypot(x, y) >= 0.35 else { return nil }
        return -atan2(y, x) * 180 / Double.pi
    }

    static func ortalama(_ acilar: [Double]) -> Double? {
        guard !acilar.isEmpty else { return nil }
        var x = 0.0
        var y = 0.0
        for aci in acilar {
            let radyan = aci * Double.pi / 180
            x += cos(radyan)
            y += sin(radyan)
        }
        // Birbirini götüren yönler tek bir güvenilir açı vermez.
        guard hypot(x, y) / Double(acilar.count) >= 0.2 else { return nil }
        return atan2(y, x) * 180 / Double.pi
    }

    static func adimUzunlugu(mesafe: Double, adim: Int) -> Double? {
        guard mesafe.isFinite, mesafe > 0, adim > 0 else { return nil }
        let uzunluk = mesafe / Double(adim)
        return (0.2...1.5).contains(uzunluk) ? uzunluk : nil
    }
}

private final class AdimKalibrasyonu {
    private let sayac = CMPedometer()
    private let anahtar = "kapali_alan.adim_uzunlugu_metres"
    private var baslangic: Date?
    private var islemSuruyor = false

    func isle(_ call: FlutterMethodCall, _ sonuc: @escaping FlutterResult) {
        switch call.method {
        case "oku":
            sonuc(UserDefaults.standard.object(forKey: anahtar) as? Double)
        case "iptal":
            baslangic = nil
            sonuc(nil)
        case "baslat":
            guard !islemSuruyor, baslangic == nil else {
                sonuc(hata("Önce mevcut ölçümü bitirin veya iptal edin."))
                return
            }
            guard CMPedometer.isStepCountingAvailable() else {
                sonuc(hata("Adım sayacı bu cihazda kullanılamıyor."))
                return
            }
            let simdi = Date()
            islemSuruyor = true
            // İlk izin istemi varsa yürüyüş başlangıcını izin yanıtından sonra al.
            sayac.queryPedometerData(from: simdi.addingTimeInterval(-1), to: simdi) { _, hata in
                DispatchQueue.main.async {
                    self.islemSuruyor = false
                    guard hata == nil else {
                        sonuc(self.hata("Adım sayacı açılamadı. Hareket ve Fitness iznini kontrol edin."))
                        return
                    }
                    self.baslangic = Date()
                    sonuc(nil)
                }
            }
        case "bitir":
            guard !islemSuruyor, let baslangic,
                  let mesafe = (call.arguments as? NSNumber)?.doubleValue,
                  mesafe.isFinite, mesafe > 0 else {
                sonuc(hata("Ölçüm başlangıcı veya mesafe geçersiz."))
                return
            }
            islemSuruyor = true
            sayac.queryPedometerData(from: baslangic, to: Date()) { veri, hata in
                DispatchQueue.main.async {
                    self.islemSuruyor = false
                    guard self.baslangic == baslangic else {
                        sonuc(self.hata("Ölçüm iptal edildi."))
                        return
                    }
                    guard hata == nil, let adim = veri?.numberOfSteps.intValue else {
                        sonuc(self.hata("Ölçümde adım sayısı okunamadı."))
                        return
                    }
                    guard let uzunluk = HareketHesabi.adimUzunlugu(mesafe: mesafe, adim: adim) else {
                        sonuc(self.hata("Geçerli bir adım boyu hesaplanamadı. Ölçümü iptal edip yeniden deneyin."))
                        return
                    }
                    UserDefaults.standard.set(uzunluk, forKey: self.anahtar)
                    self.baslangic = nil
                    sonuc(["adim": adim, "uzunluk": uzunluk])
                }
            }
        default:
            sonuc(FlutterMethodNotImplemented)
        }
    }

    private func hata(_ mesaj: String) -> FlutterError {
        FlutterError(code: "kalibrasyon", message: mesaj, details: nil)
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
    private var sonAdim: (toplam: Int, zaman: Date)?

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
        let sistemBaslangici = Date(timeIntervalSinceNow: -ProcessInfo.processInfo.systemUptime)
        hareket.deviceMotionUpdateInterval = 1.0 / 30
        hareket.startDeviceMotionUpdates(using: .xArbitraryZVertical, to: .main) { [weak self] veri, hata in
            guard let self, self.oturum == kimlik else { return }
            guard let veri, hata == nil else {
                self.durdur()
                events(FlutterError(code: "yon", message: "Yön sensörü okunamadı.", details: nil))
                return
            }
            let matris = veri.attitude.rotationMatrix
            let zaman = sistemBaslangici.addingTimeInterval(veri.timestamp)
            let aci = HareketHesabi.yon(
                gy: veri.gravity.y, gz: veri.gravity.z,
                m21: matris.m21, m22: matris.m22, m31: matris.m31, m32: matris.m32
            )
            guard let ilk = self.ilkAci else {
                guard let aci else {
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
            let donus = aci.map { $0 - ilk }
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
                let toplam = veri.numberOfSteps.intValue
                let yeniAdimlar = toplam - (self.sonAdim?.toplam ?? 0)
                guard yeniAdimlar > 0 else { return }
                let baslangic = max(veri.startDate, self.sonAdim?.zaman ?? veri.startDate)
                self.sonAdim = (toplam, veri.endDate)
                var olay: [String: Any] = ["adim": toplam]
                if let son = self.yonGecmisi.last(where: { $0.zaman <= veri.endDate }),
                   veri.endDate.timeIntervalSince(son.zaman) <= 1, let yon = son.donus {
                    if yeniAdimlar == 1 {
                        olay["donus"] = yon
                    } else {
                        let ornekler = self.yonGecmisi.filter {
                            $0.zaman >= baslangic && $0.zaman <= veri.endDate && $0.donus != nil
                        }
                        if let ilk = ornekler.first, ilk.zaman.timeIntervalSince(baslangic) <= 1,
                           let ortalama = HareketHesabi.ortalama(ornekler.compactMap({ $0.donus })) {
                            olay["donus"] = ortalama
                        }
                    }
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
        sonAdim = nil
    }
}
