import SwiftUI

struct MainTabView: View {
    @State private var selectedTab: Tab = .dashboard

    enum Tab {
        case dashboard
        case attendance
        case history
        case profile
    }

    var body: some View {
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
    }
}
