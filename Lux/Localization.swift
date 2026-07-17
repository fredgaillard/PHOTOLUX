import Foundation

/// Récupère une chaîne traduite depuis le catalogue (Localizable.xcstrings).
/// La clé est le texte français source.
func L(_ key: String) -> String {
    NSLocalizedString(key, comment: "")
}

/// Variante avec arguments de format (%@, %lld, %d…).
func L(_ key: String, _ args: CVarArg...) -> String {
    String(format: NSLocalizedString(key, comment: ""), arguments: args)
}
