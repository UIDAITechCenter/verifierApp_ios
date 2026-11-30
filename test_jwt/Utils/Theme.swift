//
//  Theme.swift
//  test_jwt
//
//  Visual language shared by the verifier screens, following the Pehchaan
//  app: cream background, ink text, teal actions, rounded cards with a warm
//  shadow. Fonts use the bundled Manrope family (system font as fallback).
//

import UIKit

enum Theme {

    // MARK: - Colors

    enum Color {
        static let background = UIColor(fromHex: "#FEF6EE")      // Pehchaan papayaWhip
        static let card = UIColor(fromHex: "#FFFFFF")
        static let ink = UIColor(fromHex: "#010F2A")             // Pehchaan inkBlue
        static let inkSecondary = UIColor(fromHex: "#010F2A").withAlphaComponent(0.6)
        static let primary = UIColor(fromHex: "#083459")         // Pehchaan teal
        static let primaryDisabled = UIColor(fromHex: "#083459").withAlphaComponent(0.35)
        static let iconBackground = UIColor(fromHex: "#EAF0F6")
        static let divider = UIColor(fromHex: "#EDE6DD")
        static let shadow = UIColor(red: 0.446, green: 0.365, blue: 0.331, alpha: 0.35) // Pehchaan card shadow
        static let success = UIColor(fromHex: "#1E7F43")
        static let successBackground = UIColor(fromHex: "#E7F4EC")
        static let error = UIColor(fromHex: "#B3261E")
        static let errorBackground = UIColor(fromHex: "#FBEAE8")
        static let tagBackground = UIColor(fromHex: "#F3EBDD")
    }

    // MARK: - Fonts

    enum Font {
        static func regular(_ size: CGFloat) -> UIFont { manrope("Manrope-Regular", size, .regular) }
        static func medium(_ size: CGFloat) -> UIFont { manrope("Manrope-Medium", size, .medium) }
        static func semibold(_ size: CGFloat) -> UIFont { manrope("Manrope-SemiBold", size, .semibold) }
        static func bold(_ size: CGFloat) -> UIFont { manrope("Manrope-ExtraBold", size, .bold) }

        private static func manrope(_ name: String, _ size: CGFloat, _ weight: UIFont.Weight) -> UIFont {
            UIFont(name: name, size: size) ?? .systemFont(ofSize: size, weight: weight)
        }
    }

    // MARK: - Metrics

    enum Metric {
        static let screenInset: CGFloat = 20
        static let cardRadius: CGFloat = 12
        static let buttonHeight: CGFloat = 50
        static let buttonRadius: CGFloat = 10
    }

    // MARK: - Builders

    /// White rounded card with Pehchaan's warm shadow.
    static func makeCard() -> UIView {
        let card = UIView()
        card.backgroundColor = Color.card
        card.layer.cornerRadius = Metric.cardRadius
        card.layer.shadowColor = Color.shadow.cgColor
        card.layer.shadowOpacity = 1
        card.layer.shadowOffset = CGSize(width: 0, height: 2)
        card.layer.shadowRadius = 3
        return card
    }

    static func makePrimaryButton(_ title: String) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = Font.semibold(16)
        button.setTitleColor(.white, for: .normal)
        button.setTitleColor(UIColor.white.withAlphaComponent(0.8), for: .disabled)
        button.backgroundColor = Color.primary
        button.layer.cornerRadius = Metric.buttonRadius
        button.heightAnchor.constraint(equalToConstant: Metric.buttonHeight).isActive = true
        return button
    }

    static func makeSecondaryButton(_ title: String) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = Font.semibold(16)
        button.setTitleColor(Color.primary, for: .normal)
        button.setTitleColor(Color.primaryDisabled, for: .disabled)
        button.backgroundColor = .clear
        button.layer.cornerRadius = Metric.buttonRadius
        button.layer.borderWidth = 1.5
        button.layer.borderColor = Color.primary.cgColor
        button.heightAnchor.constraint(equalToConstant: Metric.buttonHeight).isActive = true
        return button
    }

    /// Enables/disables a primary button with Pehchaan's dimmed disabled state.
    static func setPrimary(_ button: UIButton, enabled: Bool) {
        button.isEnabled = enabled
        button.backgroundColor = enabled ? Color.primary : Color.primaryDisabled
    }

    static func setSecondary(_ button: UIButton, enabled: Bool) {
        button.isEnabled = enabled
        button.layer.borderColor = (enabled ? Color.primary : Color.primaryDisabled).cgColor
    }

    static func makeLabel(_ text: String = "", font: UIFont, color: UIColor = Color.ink, lines: Int = 0) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = font
        label.textColor = color
        label.numberOfLines = lines
        return label
    }

    /// Round icon badge (SF Symbol on a light tint).
    static func makeIconBadge(_ systemName: String, size: CGFloat = 36) -> UIView {
        let badge = UIView()
        badge.backgroundColor = Color.iconBackground
        badge.layer.cornerRadius = size / 2
        badge.translatesAutoresizingMaskIntoConstraints = false

        let icon = UIImageView(image: UIImage(systemName: systemName))
        icon.tintColor = Color.primary
        icon.contentMode = .scaleAspectFit
        icon.translatesAutoresizingMaskIntoConstraints = false
        badge.addSubview(icon)

        NSLayoutConstraint.activate([
            badge.widthAnchor.constraint(equalToConstant: size),
            badge.heightAnchor.constraint(equalToConstant: size),
            icon.centerXAnchor.constraint(equalTo: badge.centerXAnchor),
            icon.centerYAnchor.constraint(equalTo: badge.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: size * 0.5),
            icon.heightAnchor.constraint(equalToConstant: size * 0.5)
        ])
        return badge
    }

    static func makeDivider() -> UIView {
        let divider = UIView()
        divider.backgroundColor = Color.divider
        divider.translatesAutoresizingMaskIntoConstraints = false
        divider.heightAnchor.constraint(equalToConstant: 1).isActive = true
        return divider
    }
}

// MARK: - Field names

/// Human-readable names and icons for the Aadhaar fields a verifier can request.
enum VerifierField {

    static func displayName(_ key: String) -> String {
        switch normalized(key) {
        case "residentimage": return "Photo"
        case "residentname": return "Name"
        case "dob": return "Date of birth"
        case "gender": return "Gender"
        case "address": return "Address"
        case "regionaladdress": return "Regional address"
        case "ageabove18": return "Age above 18"
        case "ageabove50": return "Age above 50"
        case "ageabove60": return "Age above 60"
        case "ageabove75": return "Age above 75"
        case "maskedmobile": return "Masked mobile"
        case "mobile": return "Mobile"
        case "email": return "Email"
        case "maskeduid": return "Masked Aadhaar"
        case "transactionid": return "Transaction ID"
        default: return key
        }
    }

    static func iconName(_ key: String) -> String {
        switch normalized(key) {
        case "residentimage": return "person.crop.square"
        case "residentname": return "person"
        case "dob": return "calendar"
        case "gender": return "person.2"
        case "address", "regionaladdress": return "house"
        case "ageabove18", "ageabove50", "ageabove60", "ageabove75": return "checkmark.seal"
        case "maskedmobile", "mobile": return "phone"
        case "email": return "envelope"
        case "maskeduid": return "creditcard"
        case "transactionid": return "number"
        default: return "doc.text"
        }
    }

    static func isImage(_ key: String) -> Bool {
        let lowered = key.lowercased()
        return lowered.contains("image") || lowered.contains("photo")
    }

    private static func normalized(_ key: String) -> String {
        key.replacingOccurrences(of: "_", with: "").replacingOccurrences(of: " ", with: "").lowercased()
    }
}
