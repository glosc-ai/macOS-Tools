//
//  ToolController.swift
//  macOSTools
//

import AppKit
import Combine
import Foundation

struct FinderQuickAction: Identifiable, Hashable {
    let id: String
    let title: String
    let description: String
    let symbolName: String
    let shellScript: String
}

@MainActor
final class ToolController: ObservableObject {
    @Published private(set) var isKeepingAwake = false
    @Published private(set) var installedActionIDs = Set<String>()
    @Published var lastError: String?

    let quickActions: [FinderQuickAction] = [
        FinderQuickAction(
            id: "Open Terminal Here",
            title: "在终端中打开",
            description: "在选中文件或文件夹所在的位置打开“终端”。",
            symbolName: "terminal",
            shellScript: """
            for item in \"$@\"; do
                if [ -d \"$item\" ]; then
                    directory=\"$item\"
                else
                    directory=$(dirname \"$item\")
                fi
                open -a Terminal \"$directory\"
            done
            """
        ),
        FinderQuickAction(
            id: "Copy Path",
            title: "复制路径",
            description: "将所选项目的完整路径复制到剪贴板。",
            symbolName: "document.on.clipboard",
            shellScript: "printf '%s\\n' \"$@\" | /usr/bin/pbcopy"
        ),
        FinderQuickAction(
            id: "Open in VS Code",
            title: "用 VS Code 打开",
            description: "使用 Visual Studio Code 打开所选项目（需已安装）。",
            symbolName: "chevron.left.forwardslash.chevron.right",
            shellScript: """
            if command -v code >/dev/null 2>&1; then
                code -n \"$@\"
            else
                open -a \"Visual Studio Code\" \"$@\"
            fi
            """
        )
    ]

    private var caffeinateProcess: Process?
    private let fileManager = FileManager.default

    init() {
        refreshInstalledActions()
    }

    deinit {
        caffeinateProcess?.terminate()
    }

    func toggleKeepingAwake() {
        isKeepingAwake ? stopKeepingAwake() : startKeepingAwake()
    }

    func isInstalled(_ action: FinderQuickAction) -> Bool {
        installedActionIDs.contains(action.id)
    }

    func setQuickAction(_ action: FinderQuickAction, installed: Bool) {
        do {
            if installed {
                try install(action)
            } else {
                try uninstall(action)
            }
            refreshInstalledActions()
        } catch {
            lastError = error.localizedDescription
            refreshInstalledActions()
        }
    }

    func openServicesFolder() {
        let directory = servicesDirectory
        do {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            NSWorkspace.shared.open(directory)
        } catch {
            lastError = "无法打开服务文件夹：\(error.localizedDescription)"
        }
    }

    private func startKeepingAwake() {
        guard caffeinateProcess == nil else { return }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
        process.arguments = ["-dimsu"]
        process.terminationHandler = { [weak self] _ in
            Task { @MainActor in
                self?.caffeinateProcess = nil
                self?.isKeepingAwake = false
            }
        }

        do {
            try process.run()
            caffeinateProcess = process
            isKeepingAwake = true
        } catch {
            lastError = "无法开启防休眠：\(error.localizedDescription)"
        }
    }

    private func stopKeepingAwake() {
        caffeinateProcess?.terminate()
        caffeinateProcess = nil
        isKeepingAwake = false
    }

    private var servicesDirectory: URL {
        fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Services", isDirectory: true)
    }

    private func workflowURL(for action: FinderQuickAction) -> URL {
        servicesDirectory
            .appendingPathComponent("\(action.id).workflow", isDirectory: true)
    }

    private func refreshInstalledActions() {
        installedActionIDs = Set(quickActions.compactMap { action in
            fileManager.fileExists(atPath: workflowURL(for: action).path) ? action.id : nil
        })
    }

    private func install(_ action: FinderQuickAction) throws {
        try fileManager.createDirectory(at: servicesDirectory, withIntermediateDirectories: true)

        let workflow = workflowURL(for: action)
        if fileManager.fileExists(atPath: workflow.path) {
            try fileManager.removeItem(at: workflow)
        }
        try fileManager.createDirectory(at: workflow.appendingPathComponent("Contents"), withIntermediateDirectories: true)

        let document = AutomatorWorkflowDocument(shellScript: action.shellScript).propertyList
        let data = try PropertyListSerialization.data(
            fromPropertyList: document,
            format: .xml,
            options: 0
        )
        try data.write(to: workflow.appendingPathComponent("Contents/document.wflow"), options: .atomic)
    }

    private func uninstall(_ action: FinderQuickAction) throws {
        let workflow = workflowURL(for: action)
        guard fileManager.fileExists(atPath: workflow.path) else { return }
        try fileManager.removeItem(at: workflow)
    }
}

private struct AutomatorWorkflowDocument {
    let shellScript: String

    var propertyList: [String: Any] {
        [
            "AMApplicationBuild": "523",
            "AMApplicationVersion": "2.10",
            "AMDocumentVersion": "2",
            "actions": [[
                "action": [
                    "AMAccepts": [
                        "Container": "List",
                        "Optional": true,
                        "Types": ["com.apple.cocoa.string"]
                    ],
                    "AMActionVersion": "2.0.3",
                    "AMApplication": "Automator",
                    "AMParameterProperties": [
                        "COMMAND_STRING": ["type": "text"],
                        "inputMethod": ["type": "select"],
                        "shell": ["type": "select"]
                    ],
                    "AMProvides": [
                        "Container": "List",
                        "Types": ["com.apple.cocoa.string"]
                    ],
                    "ActionBundlePath": "/System/Library/Automator/Run Shell Script.action",
                    "ActionName": "Run Shell Script",
                    "ActionParameters": [
                        "COMMAND_STRING": shellScript,
                        "inputMethod": 1,
                        "shell": "/bin/zsh"
                    ],
                    "BundleIdentifier": "com.apple.RunShellScript",
                    "CFBundleVersion": "2.0.3",
                    "CanShowSelectedItemsWhenRun": true
                ],
                "isViewVisible": true
            ]],
            "connectors": [],
            "workflowMetaData": [
                "applicationBundleIDs": ["com.apple.finder"],
                "applicationBundlePath": "/System/Library/CoreServices/Finder.app",
                "inputTypeIdentifier": "com.apple.cocoa.string",
                "outputTypeIdentifier": "com.apple.cocoa.string",
                "presentationMode": 15,
                "serviceInputType": "com.apple.cocoa.string",
                "serviceOutputType": "com.apple.cocoa.string",
                "serviceProcessesInput": true
            ]
        ]
    }
}
