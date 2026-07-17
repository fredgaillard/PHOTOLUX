import Foundation

/// Cœur "physique" de l'app : identique à la version web.
enum Exp {
    static let fStops: [Double] = [1.4, 2, 2.8, 4, 5.6, 8, 11, 16, 22]
    static let isos: [Int] = [100, 200, 400, 800, 1600, 3200, 6400]

    static let shutter: [(t: Double, label: String)] = [
        (8, "8 s"), (4, "4 s"), (2, "2 s"), (1, "1 s"),
        (0.5, "1/2"), (0.25, "1/4"), (0.125, "1/8"),
        (1.0/15, "1/15"), (1.0/30, "1/30"), (1.0/60, "1/60"),
        (1.0/125, "1/125"), (1.0/250, "1/250"), (1.0/500, "1/500"),
        (1.0/1000, "1/1000"), (1.0/2000, "1/2000"), (1.0/4000, "1/4000"),
        (1.0/8000, "1/8000")
    ]

    static let fastestT = 1.0/8000       // vitesse la plus rapide disponible
    static let slowestT = 8.0            // pose la plus longue disponible

    /// Dépassement de la plage : +1 = trop de lumière (au-delà de 1/8000),
    /// -1 = trop sombre (au-delà de 8 s), 0 = dans la plage.
    static func overshoot(_ t: Double) -> Int {
        if t < fastestT / 1.05 { return 1 }
        if t > slowestT * 1.05 { return -1 }
        return 0
    }

    /// icône, nom, EV (à ISO 100)
    static let scenes: [(ico: String, name: String, ev: Double)] = [
        ("☀️", "Plein soleil", 15), ("🌤", "Soleil voilé", 14), ("⛅️", "Nuageux clair", 13),
        ("☁️", "Couvert", 12), ("🌇", "Golden hour", 11), ("🏠", "Intérieur clair", 8),
        ("💡", "Intérieur", 6), ("🌃", "Rue de nuit", 4), ("🕯", "Bougie", 3)
    ]

    /// Cercle de confusion — plein format.
    static let coc = 0.029

    /// Temps de pose nécessaire (s) pour une ouverture N, un EV (ISO 100) et un ISO donnés.
    static func timeFor(_ N: Double, ev: Double, iso: Double) -> Double {
        N * N * 100 / (pow(2, ev) * iso)
    }

    /// Vitesse standard la plus proche (libellé).
    static func snapShutter(_ t: Double) -> String {
        var best = shutter[0]
        var d = Double.greatestFiniteMagnitude
        for x in shutter {
            let dd = abs(log2(x.t) - log2(t))
            if dd < d { d = dd; best = x }
        }
        return best.label
    }

    /// Profondeur de champ : renvoie (near, far) en mètres. far peut être .infinity.
    static func dofCalc(N: Double, focal: Double, distance: Double, c: Double = coc) -> (near: Double, far: Double) {
        let s = distance * 1000                      // mm
        let H = (focal * focal) / (N * c) + focal
        let Dn = (H * s) / (H + (s - focal))
        let denom = H - (s - focal)
        let Df = denom <= 0 ? Double.infinity : (H * s) / denom
        return (Dn / 1000, Df.isInfinite ? .infinity : Df / 1000)
    }

    /// Nom de scène le plus proche d'un EV.
    static func evLabel(_ ev: Double) -> (ico: String, name: String) {
        var best = scenes[0]
        var d = Double.greatestFiniteMagnitude
        for sc in scenes {
            let dd = abs(sc.ev - ev)
            if dd < d { d = dd; best = sc }
        }
        return (best.ico, best.name)
    }
}

/// Formatage "à la française" (virgule décimale), sans zéro inutile.
func frNum(_ x: Double, digits: Int = 1) -> String {    if x.isInfinite { return "∞" }
    var s = String(format: "%.\(digits)f", x)
    if s.contains(".") {
        while s.hasSuffix("0") { s.removeLast() }
        if s.hasSuffix(".") { s.removeLast() }
    }
    let sep = Locale.current.decimalSeparator ?? ","
    return s.replacingOccurrences(of: ".", with: sep)
}

/// Libellé d'un chiffre f (point décimal : 1.4, 2.8, 5.6, 11…).
func fStr(_ f: Double) -> String { String(format: "%g", f) }
