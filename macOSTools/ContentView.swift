//
//  ContentView.swift
//  macOSTools
//

import SwiftUI

struct ContentView: View {
    @StateObject private var controller = ToolController()

    var body: some View {
        NavigationSplitView {
            List {
                Label("工具箱", systemImage: "wrench.and.screwdriver")
                    .font(.headline)
                    .foregroundStyle(.primary)
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 180, ideal: 210)
        } detail: {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    header
                    sleepSection
                    quickActionsSection
                }
                .padding(32)
                .frame(maxWidth: 760, alignment: .leading)
            }
            .navigationTitle("macOS 工具箱")
        }
        .alert("操作未完成", isPresented: errorBinding) {
            Button("好", role: .cancel) { controller.lastError = nil }
        } message: {
            Text(controller.lastError ?? "未知错误")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("让常用系统操作触手可及")
                .font(.title.bold())
            Text("管理 Finder 右键快捷操作，并在需要时保持 Mac 不进入休眠。")
                .foregroundStyle(.secondary)
        }
    }

    private var sleepSection: some View {
        GroupBox {
            HStack(spacing: 16) {
                Image(systemName: controller.isKeepingAwake ? "cup.and.saucer.fill" : "cup.and.saucer")
                    .font(.system(size: 28))
                    .foregroundStyle(controller.isKeepingAwake ? .orange : .secondary)
                    .frame(width: 42)

                VStack(alignment: .leading, spacing: 4) {
                    Text("阻止系统进入休眠")
                        .font(.headline)
                    Text(controller.isKeepingAwake
                         ? "已开启：显示器、磁盘和系统将保持唤醒。"
                         : "开启后使用系统内置 caffeinate 保持唤醒。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 16)

                Toggle("阻止休眠", isOn: Binding(
                    get: { controller.isKeepingAwake },
                    set: { _ in controller.toggleKeepingAwake() }
                ))
                .toggleStyle(.switch)
                .labelsHidden()
                .accessibilityLabel("阻止系统进入休眠")
            }
            .padding(8)
        } label: {
            Label("系统休眠", systemImage: "moon.zzz")
        }
    }

    private var quickActionsSection: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 0) {
                Text("安装后，在 Finder 中选中文件或文件夹，右键并从“快速操作”或“服务”中使用。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 14)

                ForEach(controller.quickActions) { action in
                    QuickActionRow(
                        action: action,
                        isInstalled: controller.isInstalled(action),
                        onToggle: { controller.setQuickAction(action, installed: $0) }
                    )

                    if action.id != controller.quickActions.last?.id {
                        Divider().padding(.leading, 42)
                    }
                }

                HStack {
                    Button("在 Finder 中打开服务文件夹") {
                        controller.openServicesFolder()
                    }
                    .buttonStyle(.link)

                    Spacer()

                    Text("修改后可能需要重新打开 Finder 菜单。")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .padding(.top, 14)
            }
            .padding(8)
        } label: {
            Label("右键菜单管理", systemImage: "cursorarrow.click.2")
        }
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { controller.lastError != nil },
            set: { if !$0 { controller.lastError = nil } }
        )
    }
}

private struct QuickActionRow: View {
    let action: FinderQuickAction
    let isInstalled: Bool
    let onToggle: (Bool) -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: action.symbolName)
                .foregroundStyle(.tint)
                .frame(width: 30)

            VStack(alignment: .leading, spacing: 3) {
                Text(action.title)
                    .font(.headline)
                Text(action.description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 16)

            Toggle(action.title, isOn: Binding(get: { isInstalled }, set: onToggle))
                .labelsHidden()
                .accessibilityLabel(action.title)
        }
        .padding(.vertical, 10)
    }
}

#Preview {
    ContentView()
        .frame(width: 820, height: 620)
}
