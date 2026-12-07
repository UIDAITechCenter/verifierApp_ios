import UIKit

/// Verifier home: pick the Aadhaar fields to request, then start the OpenID4VP
/// (app-to-app) or legacy flow.
final class FieldSelectionViewController: UIViewController {

    // MARK: - Data

    private let fields = ["ResidentImage", "ResidentName", "Dob", "Gender", "Address", "AgeAbove18", "AgeAbove50", "AgeAbove60", "AgeAbove75", "MaskedMobile"]
    /// 1-based bit position of each field in the legacy request binary string.
    private let fieldIndices = [5, 6, 12, 13, 35, 8, 9, 10, 11, 38]
    private var binaryString = String(repeating: "0", count: 41)
    private var selectedFields: [String] = []
    /// Selected fields the OpenID request marks optional (DCQL credential
    /// set with required: false): Pehchaan lets the user skip them.
    private var optionalFields: Set<String> = []
    private var checkboxes: [UIImageView] = []
    /// Required | Optional switch per row, shown while the field is selected
    /// (nil for legacy-only fields, which can't be optional).
    private var requirementSwitches: [UISegmentedControl?] = []

    // MARK: - UI

    private let scrollView = UIScrollView()
    private let contentStack: UIStackView = {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 16
        return stack
    }()
    private let fieldsStack: UIStackView = {
        let stack = UIStackView()
        stack.axis = .vertical
        return stack
    }()
    private let selectionCountLabel = Theme.makeLabel(font: Theme.Font.medium(13), color: Theme.Color.inkSecondary)
    private let clearAllButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("Clear all", for: .normal)
        button.titleLabel?.font = Theme.Font.semibold(13)
        button.setTitleColor(Theme.Color.primary, for: .normal)
        button.isHidden = true
        return button
    }()
    private let openIDButton = Theme.makePrimaryButton("Verify with OpenID4VP")
    private let legacyButton = Theme.makeSecondaryButton("Verify with Legacy flow")

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.Color.background
        setupLayout()
        setupFieldRows()
        updateButtons()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
    }

    // MARK: - Layout

    private func setupLayout() {
        let bottomBar = makeBottomBar()
        [scrollView, bottomBar].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview($0)
        }
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        let fieldsCard = Theme.makeCard()
        fieldsStack.translatesAutoresizingMaskIntoConstraints = false
        fieldsCard.addSubview(fieldsStack)

        let sectionHeader = UIStackView(arrangedSubviews: [
            Theme.makeLabel("Details to request", font: Theme.Font.semibold(16)),
            UIView(),
            selectionCountLabel,
            clearAllButton
        ])
        sectionHeader.alignment = .center
        sectionHeader.spacing = 12
        clearAllButton.addTarget(self, action: #selector(clearAllTapped), for: .touchUpInside)

        contentStack.addArrangedSubview(makeHeader())
        contentStack.addArrangedSubview(sectionHeader)
        contentStack.addArrangedSubview(fieldsCard)
        contentStack.addArrangedSubview(Theme.makeLabel(
            "Set each selected detail to Required or Optional (OpenID4VP: the user may skip optional ones). Fields tagged “Legacy only” are not requested in the OpenID4VP flow yet.",
            font: Theme.Font.regular(12),
            color: Theme.Color.inkSecondary
        ))
        contentStack.setCustomSpacing(24, after: contentStack.arrangedSubviews[0])

        let inset = Theme.Metric.screenInset
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 16),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: inset),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -inset),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),

            fieldsStack.topAnchor.constraint(equalTo: fieldsCard.topAnchor, constant: 4),
            fieldsStack.leadingAnchor.constraint(equalTo: fieldsCard.leadingAnchor),
            fieldsStack.trailingAnchor.constraint(equalTo: fieldsCard.trailingAnchor),
            fieldsStack.bottomAnchor.constraint(equalTo: fieldsCard.bottomAnchor, constant: -4),

            bottomBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomBar.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        openIDButton.addTarget(self, action: #selector(openIDVPButtonTapped), for: .touchUpInside)
        legacyButton.addTarget(self, action: #selector(continueButtonTapped), for: .touchUpInside)
    }

    private func makeHeader() -> UIView {
        let logo = UIImageView(image: UIImage(named: "VerifierLogo"))
        logo.contentMode = .scaleAspectFit
        logo.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            logo.widthAnchor.constraint(equalToConstant: 44),
            logo.heightAnchor.constraint(equalToConstant: 44)
        ])

        let titles = UIStackView(arrangedSubviews: [
            Theme.makeLabel("Your Company", font: Theme.Font.bold(22)),
            Theme.makeLabel("Verify a customer’s details with Aadhaar App", font: Theme.Font.regular(14), color: Theme.Color.inkSecondary)
        ])
        titles.axis = .vertical
        titles.spacing = 2

        let header = UIStackView(arrangedSubviews: [logo, titles])
        header.spacing = 12
        header.alignment = .center
        return header
    }

    private func makeBottomBar() -> UIView {
        let bar = UIView()
        bar.backgroundColor = Theme.Color.background

        let divider = Theme.makeDivider()
        let buttons = UIStackView(arrangedSubviews: [openIDButton, legacyButton])
        buttons.axis = .vertical
        buttons.spacing = 12
        [divider, buttons].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            bar.addSubview($0)
        }

        let inset = Theme.Metric.screenInset
        NSLayoutConstraint.activate([
            divider.topAnchor.constraint(equalTo: bar.topAnchor),
            divider.leadingAnchor.constraint(equalTo: bar.leadingAnchor),
            divider.trailingAnchor.constraint(equalTo: bar.trailingAnchor),

            buttons.topAnchor.constraint(equalTo: divider.bottomAnchor, constant: 16),
            buttons.leadingAnchor.constraint(equalTo: bar.leadingAnchor, constant: inset),
            buttons.trailingAnchor.constraint(equalTo: bar.trailingAnchor, constant: -inset),
            buttons.bottomAnchor.constraint(equalTo: bar.safeAreaLayoutGuide.bottomAnchor, constant: -12)
        ])
        return bar
    }

    // MARK: - Field rows

    private func setupFieldRows() {
        for (index, field) in fields.enumerated() {
            fieldsStack.addArrangedSubview(makeFieldRow(field: field, tag: index))
            if index < fields.count - 1 {
                let divider = Theme.makeDivider()
                let wrapper = UIView()
                divider.translatesAutoresizingMaskIntoConstraints = false
                wrapper.addSubview(divider)
                NSLayoutConstraint.activate([
                    divider.topAnchor.constraint(equalTo: wrapper.topAnchor),
                    divider.bottomAnchor.constraint(equalTo: wrapper.bottomAnchor),
                    divider.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor, constant: 64),
                    divider.trailingAnchor.constraint(equalTo: wrapper.trailingAnchor)
                ])
                fieldsStack.addArrangedSubview(wrapper)
            }
        }
    }

    private func makeFieldRow(field: String, tag: Int) -> UIView {
        let row = UIControl()
        row.tag = tag
        row.addTarget(self, action: #selector(fieldRowTapped(_:)), for: .touchUpInside)

        let icon = Theme.makeIconBadge(VerifierField.iconName(field))
        let name = Theme.makeLabel(VerifierField.displayName(field), font: Theme.Font.semibold(15))

        let nameStack = UIStackView(arrangedSubviews: [name])
        nameStack.axis = .vertical
        nameStack.spacing = 4
        nameStack.alignment = .leading
        if !OpenIDVerifierConfig.supportedFields.contains(field) {
            nameStack.addArrangedSubview(makeTag("Legacy only"))
        }

        let checkbox = UIImageView()
        checkbox.contentMode = .scaleAspectFit
        checkbox.translatesAutoresizingMaskIntoConstraints = false
        checkboxes.append(checkbox)
        setCheckbox(checkbox, checked: false)

        let content = UIStackView(arrangedSubviews: [icon, nameStack, UIView(), checkbox])
        content.spacing = 14
        content.alignment = .center
        content.isUserInteractionEnabled = false
        content.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(content)

        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: row.topAnchor, constant: 12),
            content.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -12),
            content.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
            content.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16),
            checkbox.widthAnchor.constraint(equalToConstant: 24),
            checkbox.heightAnchor.constraint(equalToConstant: 24)
        ])

        // Required | Optional, under the row while the field is selected.
        guard OpenIDVerifierConfig.supportedFields.contains(field) else {
            requirementSwitches.append(nil)
            return row
        }
        let requirement = makeRequirementSwitch(tag: tag)
        requirementSwitches.append(requirement)
        let switchRow = UIView()
        switchRow.isHidden = true
        requirement.translatesAutoresizingMaskIntoConstraints = false
        switchRow.addSubview(requirement)
        NSLayoutConstraint.activate([
            requirement.topAnchor.constraint(equalTo: switchRow.topAnchor),
            requirement.bottomAnchor.constraint(equalTo: switchRow.bottomAnchor, constant: -12),
            requirement.leadingAnchor.constraint(equalTo: switchRow.leadingAnchor, constant: 64),
            requirement.widthAnchor.constraint(equalToConstant: 200),
            requirement.heightAnchor.constraint(equalToConstant: 30)
        ])
        let container = UIStackView(arrangedSubviews: [row, switchRow])
        container.axis = .vertical
        return container
    }

    private func makeRequirementSwitch(tag: Int) -> UISegmentedControl {
        let control = UISegmentedControl(items: ["Required", "Optional"])
        control.tag = tag
        control.selectedSegmentIndex = 0
        control.selectedSegmentTintColor = Theme.Color.primary
        control.setTitleTextAttributes([.font: Theme.Font.medium(13), .foregroundColor: UIColor.white], for: .selected)
        control.setTitleTextAttributes([.font: Theme.Font.medium(13), .foregroundColor: Theme.Color.ink], for: .normal)
        control.addTarget(self, action: #selector(requirementChanged(_:)), for: .valueChanged)
        return control
    }

    private func makeTag(_ text: String) -> UIView {
        let label = Theme.makeLabel(text, font: Theme.Font.medium(11), color: Theme.Color.inkSecondary, lines: 1)
        label.translatesAutoresizingMaskIntoConstraints = false
        let tag = UIView()
        tag.backgroundColor = Theme.Color.tagBackground
        tag.layer.cornerRadius = 4
        tag.addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: tag.topAnchor, constant: 2),
            label.bottomAnchor.constraint(equalTo: tag.bottomAnchor, constant: -2),
            label.leadingAnchor.constraint(equalTo: tag.leadingAnchor, constant: 6),
            label.trailingAnchor.constraint(equalTo: tag.trailingAnchor, constant: -6)
        ])
        return tag
    }

    private func setCheckbox(_ checkbox: UIImageView, checked: Bool) {
        let config = UIImage.SymbolConfiguration(pointSize: 22, weight: .regular)
        checkbox.image = UIImage(systemName: checked ? "checkmark.square.fill" : "square", withConfiguration: config)
        checkbox.tintColor = checked ? Theme.Color.primary : Theme.Color.inkSecondary.withAlphaComponent(0.4)
    }

    // MARK: - Selection

    /// Tap selects / unselects. A selected OpenID field shows the
    /// Required | Optional switch (starts at Required).
    @objc private func fieldRowTapped(_ sender: UIControl) {
        let field = fields[sender.tag]
        let fieldIndex = fieldIndices[sender.tag] - 1
        let isSelected = selectedFields.contains(field)

        if isSelected {
            selectedFields.removeAll { $0 == field }
            optionalFields.remove(field)
            updateBinaryString(at: fieldIndex, with: "0")
        } else {
            selectedFields.append(field)
            updateBinaryString(at: fieldIndex, with: "1")
        }
        setCheckbox(checkboxes[sender.tag], checked: !isSelected)
        showRequirementSwitch(at: sender.tag, visible: !isSelected)

        print("Selected Fields: \(selectedFields.joined(separator: ", "))")
        print("Binary String: \(binaryString)")
        updateButtons()
    }

    /// Required | Optional changed for a selected field.
    @objc private func requirementChanged(_ sender: UISegmentedControl) {
        let field = fields[sender.tag]
        if sender.selectedSegmentIndex == 1 {
            optionalFields.insert(field)
        } else {
            optionalFields.remove(field)
        }
        print("Optional Fields: \(optionalFields.sorted().joined(separator: ", "))")
    }

    /// Shows (reset to Required) or hides a row's Required | Optional switch.
    private func showRequirementSwitch(at index: Int, visible: Bool) {
        guard let control = requirementSwitches[index] else { return }
        control.selectedSegmentIndex = 0
        UIView.animate(withDuration: 0.2) {
            control.superview?.isHidden = !visible
            self.fieldsStack.layoutIfNeeded()
        }
    }

    /// Unchecks every field and resets the legacy binary string.
    @objc private func clearAllTapped() {
        selectedFields.removeAll()
        optionalFields.removeAll()
        requirementSwitches.indices.forEach { showRequirementSwitch(at: $0, visible: false) }
        binaryString = String(repeating: "0", count: binaryString.count)
        checkboxes.forEach { setCheckbox($0, checked: false) }
        print("Selection cleared")
        updateButtons()
    }

    private func updateBinaryString(at index: Int, with value: String) {
        var binaryArray = Array(binaryString)
        binaryArray[index] = Character(value)
        binaryString = String(binaryArray)
    }

    private func updateButtons() {
        let count = selectedFields.count
        selectionCountLabel.text = count == 0 ? "None selected" : "\(count) selected"
        clearAllButton.isHidden = count == 0
        // OpenID works with no selection too (backend default claims); legacy needs at least one.
        Theme.setSecondary(legacyButton, enabled: count > 0)
    }

    // MARK: - Actions

    @objc private func continueButtonTapped() {
        let nextViewController = VerificationScreenViewController()
        nextViewController.binaryString = binaryString
        nextViewController.selectedFieldsForVerification = selectedFields
        nextViewController.isOpenIDFlow = false
        navigationController?.pushViewController(nextViewController, animated: true)
    }

    @objc private func openIDVPButtonTapped() {
        let nextViewController = VerificationScreenViewController()
        nextViewController.selectedFieldsForVerification = selectedFields
        nextViewController.optionalFieldsForVerification = optionalFields
        nextViewController.isOpenIDFlow = true
        navigationController?.pushViewController(nextViewController, animated: true)
    }
}
