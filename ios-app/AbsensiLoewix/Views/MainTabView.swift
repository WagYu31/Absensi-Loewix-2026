import SwiftUI

struct MainTabView: View {
    @EnvironmentObject private var checkoutReminder: CheckoutReminderManager
    @State private var selectedTab: Tab = .dashboard

    enum Tab {
        case dashboard
        case attendance
        case services
        case history
        case profile
    }

    var body: some View {
        ZStack {
            TabView(selection: $selectedTab) {
                DashboardView(onOpenAttendance: { selectedTab = .attendance })
                    .tabItem {
                        Label("Beranda", systemImage: "house.fill")
                    }
                    .tag(Tab.dashboard)

                AttendanceView()
                    .tabItem {
                        Label("Presensi", systemImage: "camera.viewfinder")
                    }
                    .tag(Tab.attendance)

                ServicesHubView()
                    .tabItem {
                        Label("Layanan", systemImage: "square.grid.2x2.fill")
                    }
                    .tag(Tab.services)

                HistoryView()
                    .tabItem {
                        Label("Riwayat", systemImage: "calendar.badge.clock")
                    }
                    .tag(Tab.history)

                ProfileView()
                    .tabItem {
                        Label("Profil", systemImage: "person.crop.circle.fill")
                    }
                    .tag(Tab.profile)
            }

            // Chika Retno Sari Checkout Reminder Mascot Overlay
            if checkoutReminder.showCheckoutMascot {
                ChikaMascotOverlay(
                    mode: .checkoutReminder,
                    onPrimaryAction: {
                        checkoutReminder.showCheckoutMascot = false
                        selectedTab = .attendance
                    },
                    onDismiss: {
                        checkoutReminder.dismissForToday()
                    }
                )
                .transition(.opacity)
                .zIndex(40)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: checkoutReminder.showCheckoutMascot)
        .task {
            await checkoutReminder.requestNotificationPermissionIfNeeded()
        }
    }
}
